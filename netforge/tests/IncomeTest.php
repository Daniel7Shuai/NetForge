<?php
declare(strict_types=1);

// Run: php tests/IncomeTest.php   (needs the netforge database with schema_balance.sql)
// Who earns: gear mounted in a rack; routers and switches earn nothing but boost every device behind them.
// Makes its own student and removes it after.

require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\Money;
use NetForge\Progress\Income;

$passed = 0;
$failed = 0;
function check(string $name, mixed $got, mixed $want): void
{
    global $passed, $failed;
    if ($got === $want) {
        $passed++;
        echo "  ok    $name\n";
    } else {
        $failed++;
        echo "  FAIL  $name: got " . var_export($got, true) . ', want ' . var_export($want, true) . "\n";
    }
}

$tag = 'zt' . random_int(1000, 9999);
Db::exec('INSERT INTO users (username, email, password_hash, role) VALUES (?, ?, ?, "student")',
    ["{$tag}_inc", "{$tag}_inc@netforge.test", password_hash('x-password-1', PASSWORD_DEFAULT)]);
$uid = (int) Db::pdo()->lastInsertId();
$n = 0;
$dev = function (string $code, int $tier = 1, bool $racked = false) use ($uid, &$n): int {
    Db::exec('INSERT INTO devices (user_id, item_code, label, location, tile_x, tile_y, fixed, tier, rack_u) VALUES (?, ?, ?, "garage", ?, 0, 0, ?, ?)',
        [$uid, $code, $code . '-' . ++$n, $n, $tier, $racked ? 1 : null]);
    $id = (int) Db::pdo()->lastInsertId();
    if ($racked) { // a PDU in the same rack, so it has power
        Db::exec('INSERT INTO devices (user_id, item_code, label, location, tile_x, tile_y, fixed, rack_u) VALUES (?, "pdu", ?, "garage", ?, 0, 0, 12)', [$uid, 'pdu-' . $n, $n]);
        Db::exec('INSERT INTO cables (user_id, cable_code, a_device_id, a_port, b_device_id, b_port, status) VALUES (?, "power", ?, "PWR", ?, "Out1", "up")', [$uid, $id, (int) Db::pdo()->lastInsertId()]);
    }
    return $id;
};
$port = 0;
$link = function (int $a, int $b) use ($uid, &$port): void { // each cable on its own port (one cable per port)
    Db::exec('INSERT INTO cables (user_id, cable_code, a_device_id, a_port, b_device_id, b_port, status) VALUES (?, "copper", ?, ?, ?, ?, "up")',
        [$uid, $a, 'p' . ++$port, $b, 'p' . ++$port]);
};
$rate = fn () => round(Income::summary($uid)['gross'], 2); // before the electricity bill (PowerTest covers that)
$server = (int) Db::one('SELECT income_per_sec r FROM item_types WHERE code = "server"')['r'];

try {
    echo "Only gear in a rack earns\n";
    $isp = $dev('isp_box');
    $srv = $dev('server', 1, true);
    $link($isp, $srv);
    check('a racked server straight to the ISP box', $rate(), (float) $server);
    Db::exec('UPDATE devices SET rack_u = NULL WHERE id = ?', [$srv]);
    check('the same server standing on the floor earns nothing', $rate(), 0.0);
    Db::exec('UPDATE devices SET rack_u = 1 WHERE id = ?', [$srv]);

    Db::exec('DELETE FROM cables WHERE user_id = ? AND cable_code <> "power"', [$uid]);
    $router = $dev('home_router');
    $link($isp, $router);
    check('a router on its own earns nothing', $rate(), 0.0);
    $link($router, $srv);
    check('a home router boosts the server behind it by 25%', $rate(), round($server * 1.25, 2));

    Db::exec('UPDATE devices SET tier = 3 WHERE id = ?', [$router]);
    check('a tier-3 router boosts twice as much (50%)', $rate(), round($server * 1.5, 2));
    Db::exec('UPDATE devices SET tier = 1 WHERE id = ?', [$router]);

    // ISP -> router -> switch -> server: boosts multiply
    Db::exec('DELETE FROM cables WHERE user_id = ? AND cable_code <> "power"', [$uid]);
    $switch = $dev('switch8');
    $link($isp, $router);
    $link($router, $switch);
    $link($switch, $srv);
    check('router and switch in a row multiply (x1.25 x1.4)', $rate(), round($server * 1.25 * 1.4, 2));
    check('only the server shows coins', array_keys(Income::summary($uid)['byDevice']), [$srv]);

    echo "Phones and Wi-Fi\n";
    Db::exec('DELETE FROM cables WHERE user_id = ? AND cable_code <> "power"', [$uid]);
    Db::exec('DELETE FROM devices WHERE user_id = ? AND id <> ?', [$uid, $isp]);
    $phone = $dev('iot_camera');
    $ap = $dev('ap_pt');
    $link($isp, $ap);
    check('a camera on Wi-Fi earns nothing', $rate(), 0.0);
    $srv = $dev('server', 1, true);
    $link($isp, $srv);
    check('a racked server next to it does', $rate(), (float) $server);
    $nc = $dev('net_ctrl');
    $link($isp, $nc);
    check('a Network Controller lifts everything by 10%', $rate(), round($server * 1.1, 2));

    echo "Standing on the floor\n";
    Db::exec('UPDATE users SET location = "garage" WHERE id = ?', [$uid]);
    Db::exec('INSERT INTO inventory (user_id, item_code, quantity) VALUES (?, "iot_camera", 2)', [$uid]);
    $err = function (callable $fn): string { try { $fn(); return 'no error'; } catch (\NetForge\GameError $e) { return $e->getMessage(); } };
    check('a camera can stand on open floor', str_starts_with(\NetForge\Rules::place($uid, 'iot_camera', 8, 8), 'CAM'), true);
    check('but not on a wall', str_starts_with($err(fn () => \NetForge\Rules::place($uid, 'iot_camera', 8, 0)), 'It goes on any open bit of floor'), true);
    check('nor on top of another device', str_contains($err(fn () => \NetForge\Rules::place($uid, 'iot_camera', 8, 8)), 'already there'), true);

    echo "Money in messages\n";
    check('thousands', Money::short(4000), '4k');
    check('millions', Money::short(3141592), '3.14M');
    check('hundreds of millions keep their zeros', Money::short(120000000), '120M');
    check('billions', Money::short(1400000000), '1.4B');
    check('under a thousand', Money::short(950), '950');
} finally {
    Db::exec('DELETE FROM users WHERE id = ?', [$uid]);
}

echo "\n$passed passed, $failed failed\n";
exit($failed ? 1 : 0);
