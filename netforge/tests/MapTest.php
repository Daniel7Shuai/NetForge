<?php
declare(strict_types=1);

// Run: php tests/MapTest.php   (needs the netforge database)
// The redesigned floor plans: every room and spot can be walked to, and old gear moves onto them.
// Makes its own student and removes it after.

require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\Layout;
use NetForge\MapMigration;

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

echo "Floor plans\n";
foreach (['garage', 'office', 'datacentre'] as $code) {
    $loc = Layout::location($code);
    [$cols, $rows] = Layout::size($code);
    // what the player can't walk through: walls, the partition, furniture, fixtures and built-in spots
    $blocked = Layout::staticBlocked($code);
    $spawn = $loc['spawn']['x'] . ',' . $loc['spawn']['y'];
    check("$code: the spawn is open floor", isset($blocked[$spawn]), false);
    $seen = [$spawn => true];
    $queue = [[$loc['spawn']['x'], $loc['spawn']['y']]];
    while ($queue) {
        [$x, $y] = array_shift($queue);
        foreach ([[1, 0], [-1, 0], [0, 1], [0, -1]] as [$dx, $dy]) {
            $nx = $x + $dx;
            $ny = $y + $dy;
            $k = "$nx,$ny";
            if ($nx >= 0 && $ny >= 0 && $nx < $cols && $ny < $rows && !isset($blocked[$k]) && !isset($seen[$k])) {
                $seen[$k] = true;
                $queue[] = [$nx, $ny];
            }
        }
    }
    $near = function (int $x, int $y, int $h) use ($seen): bool { // a walkable tile next to the spot
        for ($j = -1; $j <= $h; $j++) {
            foreach ([[$x - 1, $y + $j], [$x + 1, $y + $j], [$x, $y + $j]] as [$ax, $ay]) {
                if (isset($seen["$ax,$ay"])) {
                    return true;
                }
            }
        }
        return false;
    };
    $unreachable = array_values(array_filter($loc['slots'], fn ($s) => !$near($s['x'], $s['y'], $s['h'])));
    check("$code: every spot can be walked up to", array_map(fn ($s) => "{$s['kind']} {$s['x']},{$s['y']}", $unreachable), []);
    $closed = array_values(array_filter($loc['rooms'] ?? [], function ($r) use ($seen): bool {
        for ($x = $r['x']; $x < $r['x'] + $r['w']; $x++) {
            for ($y = $r['y']; $y < $r['y'] + $r['h']; $y++) {
                if (isset($seen["$x,$y"])) {
                    return false;
                }
            }
        }
        return true;
    }));
    check("$code: every room can be walked into", array_column($closed, 'name'), []);
    $onWalls = array_values(array_filter($loc['slots'], fn ($s) => isset(Layout::wallTiles($code)[$s['x'] . ',' . $s['y']])));
    check("$code: no spot is inside a wall", count($onWalls), 0);
}
foreach (['garage', 'office', 'datacentre'] as $code) { // a small workshop, and the rest is floor for racks
    check("the $code has no built-in rack spots: racks go anywhere", count(array_filter(Layout::location($code)['slots'], fn ($s) => $s['kind'] === 'rack')), 0);
    check("the $code has a desk computer for console cables", in_array('desk_pc', array_column(Layout::location($code)['fixtures'], 'item'), true), true);
}
check('the office and datacentre each have a workshop', [in_array('Workshop', array_column(Layout::location('office')['rooms'], 'name'), true), in_array('Workshop', array_column(Layout::location('datacentre')['rooms'], 'name'), true)], [true, true]);
foreach (['garage', 'office', 'datacentre'] as $code) { // the two areas every place has: build at the bench, everything else at the PC
    $types = array_column(Layout::location($code)['furniture'], 'type');
    check("the $code has a workbench and a computer desk", [in_array('workbench', $types, true), in_array('pcdesk', $types, true)], [true, true]);
}

echo "Moving old gear (version 7: a workshop and a server floor, money from racks)\n";
$tag = 'zt' . random_int(1000, 9999);
Db::exec('INSERT INTO users (username, email, password_hash, role, credits, level, location, pos_x, pos_y, map_version) VALUES (?, ?, ?, "student", 1000, 9, "datacentre", 8, 3, 6)',
    ["{$tag}_map", "{$tag}_map@netforge.test", password_hash('x-password-1', PASSWORD_DEFAULT)]);
$uid = (int) Db::pdo()->lastInsertId();
$dev = function (string $code, string $loc, int $x, int $y, ?int $u = null) use ($uid): int {
    Db::exec('INSERT INTO devices (user_id, item_code, label, location, tile_x, tile_y, rack_u) VALUES (?, ?, ?, ?, ?, ?, ?)', [$uid, $code, strtoupper($code) . "-T$x-$y", $loc, $x, $y, $u]);
    return (int) Db::pdo()->lastInsertId();
};
$qty = fn (string $code) => (int) (Db::one('SELECT quantity FROM inventory WHERE user_id = ? AND item_code = ?', [$uid, $code])['quantity'] ?? 0);
$there = fn (int $id) => Db::one('SELECT 1 x FROM devices WHERE id = ?', [$id]) !== null;
try {
    Db::exec('INSERT INTO user_locations (user_id, location) VALUES (?, "datacentre")', [$uid]);
    $isp = $dev('isp_box', 'garage', 10, 1);
    Db::exec('UPDATE devices SET fixed = 1 WHERE id = ?', [$isp]);
    $router = $dev('home_router', 'garage', 6, 2);          // on the old garage shelf
    $old = $dev('server', 'datacentre', 3, 3, 1);            // in an old built-in rack
    $garageSw = $dev('switch8', 'garage', 9, 2, 5);          // in the garage's old rack, which moves to the back
    Db::exec('INSERT INTO user_furniture (user_id, item_code, location, tile_x, tile_y) VALUES (?, "server_rack", "datacentre", 20, 12)', [$uid]);
    $mine = $dev('server', 'datacentre', 20, 12, 1);         // in a rack the student bought: stays
    $bench = $dev('ap_pt', 'datacentre', 2, 2);              // where the datacentre's workbench is now
    Db::exec('INSERT INTO staff (user_id, name, role, level, salary_pct, location, resume) VALUES (?, "T admin", "admin", 1, 50, "datacentre", "{}")', [$uid]);
    MapMigration::run($uid);
    $r = Db::one('SELECT tile_x, tile_y FROM devices WHERE id = ?', [$router]);
    check('the router moved along with the garage shelf', [(int) $r['tile_x'], (int) $r['tile_y']], [10, 2]);
    check('the server in the old built-in rack went back', [$there($old), $qty('server')], [false, 1]);
    $g = Db::one('SELECT tile_x, tile_y, rack_u FROM devices WHERE id = ?', [$garageSw]);
    check('the garage rack’s switch moved with the rack', [(int) $g['tile_x'], (int) $g['tile_y'], (int) $g['rack_u']], [9, 9, 5]);
    check('the server in the student’s own rack stayed', $there($mine), true);
    check('gear on the new workbench went back', [$there($bench), $qty('ap_pt')], [false, 1]);
    check('the admin stays on', array_column(Db::all('SELECT role FROM staff WHERE user_id = ?', [$uid]), 'role'), ['admin']);
    check('a desk computer in the garage and the datacentre', array_column(Db::all('SELECT location FROM devices WHERE user_id = ? AND item_code = "desk_pc" ORDER BY location', [$uid]), 'location'), ['datacentre', 'garage']);
    check('the garage has its own rack', Db::one('SELECT tile_x, tile_y FROM user_furniture WHERE user_id = ? AND location = "garage"', [$uid]), ['tile_x' => 9, 'tile_y' => 9]);
    $u = Db::one('SELECT pos_x, pos_y FROM users WHERE id = ?', [$uid]);
    check('a student inside a new wall moved to the entrance', [(int) $u['pos_x'], (int) $u['pos_y']], [10, 17]);
    check('the student is told', str_contains(implode(' ', array_column(Db::all('SELECT message FROM event_log WHERE user_id = ?', [$uid]), 'message')), 'only from servers in racks'), true);
    $credits = (int) Db::one('SELECT credits FROM users WHERE id = ?', [$uid])['credits'];
    MapMigration::run($uid);
    check('it only runs once', [(int) Db::one('SELECT credits FROM users WHERE id = ?', [$uid])['credits'], (int) Db::one('SELECT COUNT(*) n FROM devices WHERE user_id = ? AND item_code = "desk_pc"', [$uid])['n']], [$credits, 2]);
    echo "Version 8: servers get a power inlet, and the ones in racks are plugged in\n";
    Db::exec('UPDATE users SET map_version = 7 WHERE id = ?', [$uid]);
    $pduIn = $dev('pdu', 'datacentre', 22, 12, 12);
    $web = $dev('server', 'datacentre', 22, 12, 3);
    check('before: the server has no power cable', Db::one('SELECT 1 x FROM cables WHERE a_device_id = ? AND cable_code = "power"', [$web]), null);
    MapMigration::run($uid);
    check('after: plugged into its rack’s PDU', Db::one('SELECT b_device_id d, a_port ap FROM cables WHERE a_device_id = ? AND cable_code = "power"', [$web]), ['d' => $pduIn, 'ap' => 'PWR']);
    check('and the player is told', str_contains(implode(' ', array_column(Db::all('SELECT message FROM event_log WHERE user_id = ?', [$uid]), 'message')), 'power inlet'), true);
} finally {
    Db::exec('DELETE FROM users WHERE id = ?', [$uid]);
}

echo "\n$passed passed, $failed failed\n";
exit($failed ? 1 : 0);
