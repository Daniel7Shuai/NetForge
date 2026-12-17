<?php
declare(strict_types=1);

// Run: php tests/ServerTest.php   (needs the netforge database with schema_servers.sql)
// Servers built by hand: parts, what fits, operating systems, hosting, racking, power and data
// cables, income, and the laptop -> first server start. Makes its own student and removes it after.

require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\Facility;
use NetForge\GameError;
use NetForge\GameState;
use NetForge\Layout;
use NetForge\MapMigration;
use NetForge\Progress\Income;
use NetForge\Racks;
use NetForge\Rules;
use NetForge\Servers;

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
function err(callable $fn): string
{
    try {
        $fn();
        return 'no error';
    } catch (GameError $e) {
        return $e->getMessage();
    }
}

$tag = 'zt' . random_int(1000, 9999);
Db::exec('INSERT INTO users (username, email, password_hash, role, credits, level, location, map_version) VALUES (?, ?, ?, "student", 5000, 1, "garage", ?)',
    ["{$tag}_srv", "{$tag}_srv@netforge.test", password_hash('x-password-1', PASSWORD_DEFAULT), MapMigration::VERSION]);
$uid = (int) Db::pdo()->lastInsertId();
$give = fn (string $code, int $n = 1) => Rules::giveItem($uid, $code, $n);
$has = fn (string $code) => (int) (Db::one('SELECT quantity FROM inventory WHERE user_id = ? AND item_code = ?', [$uid, $code])['quantity'] ?? 0);
$id = fn (string $label) => (int) Db::one('SELECT id FROM devices WHERE user_id = ? AND label = ?', [$uid, $label])['id'];
$shop = fn (string $code) => (int) Db::one('SELECT id FROM shop_items WHERE item_code = ? AND seller IS NULL ORDER BY quantity LIMIT 1', [$code])['id'];
$price = fn (string $code) => (int) Db::one('SELECT price FROM shop_items WHERE item_code = ? AND seller IS NULL', [$code])['price'];
$credits = fn (int $n) => Db::exec('UPDATE users SET credits = ? WHERE id = ?', [$n, $uid]);
$build = fn (int $bid) => array_column(Servers::builds($uid), null, 'id')[$bid];
$offer = fn (int $bid, string $app) => array_column(Servers::offers($build($bid)), null, 'code')[$app];
$gross = fn () => round(Income::summary($uid)['gross'], 2);

try {
    echo "The start: a laptop, then a first server\n";
    NetForge\Starter::give($uid);
    $rack = Layout::slotsFor('garage', ['rack']);
    check('the garage has one rack', count($rack), 1);
    [$rx, $ry] = [$rack[0]['x'], $rack[0]['y']];
    Rules::place($uid, 'laptop', 2, 2);
    $credits(5000);
    check('the starter bundle costs more than a new student has', str_contains(err(fn () => Rules::buy($uid, $shop('bundle_start'))), 'more credits'), true);
    check('a desktop is not a level 1 buy', str_contains(err(fn () => Rules::buy($uid, $shop('pc'))), 'Reach level 4'), true);
    $credits(9500);
    Rules::buy($uid, $shop('bundle_start'));
    check('the bundle is a full set', [$has('chassis_1u'), $has('board_s2'), $has('cpu_s4'), $has('ram_8'), $has('hdd_1'), $has('pdu'), $has('switch_mini'), $has('copper'), $has('crossover'), $has('power')], array_fill(0, 10, 1));
    check('and it is spent', (int) Db::one('SELECT credits FROM users WHERE id = ?', [$uid])['credits'], 0);
    check('the bundle itself is not an item', $has('bundle_start'), 0);
    check('objective: parts', [Servers::reached($uid, 'parts'), Servers::reached($uid, 'built')], [true, false]);

    echo "On the workbench\n";
    $give('cpu_p4');
    $give('ram_64');
    $give('nvme_1');
    $give('gpu_mid');
    $give('board_s8');
    $s1 = Servers::start($uid, 'chassis_1u');
    check('a chassis starts a server', [$build($s1)['name'], $build($s1)['on_bench'], $has('chassis_1u')], ['Server-1', true, 0]);
    check('no chassis left, no server', str_contains(err(fn () => Servers::start($uid, 'chassis_1u')), 'You have no Slim 1U chassis'), true);
    check('the board goes in first', str_contains(err(fn () => Servers::fit($uid, $s1, 'cpu_s4')), 'motherboard first'), true);
    check('NVMe needs a board too', str_contains(err(fn () => Servers::fit($uid, $s1, 'nvme_1')), 'M.2 slot'), true);
    check('a big board is too big for 1U', str_contains(err(fn () => Servers::fit($uid, $s1, 'board_s8')), 'too big for a 1U'), true);
    Servers::fit($uid, $s1, 'board_s2');
    check('one board only', str_contains(err(fn () => Servers::fit($uid, $s1, 'board_s2')), 'already a motherboard'), true);
    check('the wrong socket is refused', str_contains(err(fn () => Servers::fit($uid, $s1, 'cpu_p4')), 'Wrong socket'), true);
    check('and the part stays in the inventory', $has('cpu_p4'), 1);
    Servers::fit($uid, $s1, 'cpu_s4');
    check('DDR5 does not fit a DDR4 board', str_contains(err(fn () => Servers::fit($uid, $s1, 'ram_64')), 'takes DDR4'), true);
    Servers::fit($uid, $s1, 'ram_8', 1);
    check('RAM goes in the slot picked', $build($s1)['parts']['ram'], [null, 'ram_8']);
    check('a full-size GPU does not fit 1U', str_contains(err(fn () => Servers::fit($uid, $s1, 'gpu_mid')), 'too big for a 1U'), true);
    check('still missing its drive', Servers::missing($build($s1)), ['storage']);
    check('so no system yet', str_contains(err(fn () => Servers::installOs($uid, $s1, 'anvil')), 'still needs storage'), true);
    check('and no rack', str_contains(err(fn () => Servers::rack($uid, $s1, $rx, $ry)), 'isn’t finished'), true);
    Servers::fit($uid, $s1, 'hdd_1');
    check('complete', [Servers::missing($build($s1)), Servers::reached($uid, 'built')], [[], true]);
    $give('copper');
    check('a part you don’t have', str_contains(err(fn () => Servers::fit($uid, $s1, 'ram_8')), 'You have no 8 GB'), true);
    check('a cable is not a part', str_contains(err(fn () => Servers::fit($uid, $s1, 'copper')), 'isn’t a server part'), true);
    check('the board stays while things are on it', str_contains(err(fn () => Servers::take($uid, $s1, 'board')), 'everything off'), true);

    echo "Operating system and hosting\n";
    check('nothing to host without a system', str_contains(err(fn () => Servers::host($uid, $s1, 'web')), 'operating system'), true);
    check('the paid one waits for level 3', str_contains(err(fn () => Servers::installOs($uid, $s1, 'bastion')), 'level 3'), true);
    Servers::installOs($uid, $s1, 'anvil');
    check('installed on the first drive', [$build($s1)['os'], $build($s1)['boot']], ['anvil', 'drive:0']);
    check('earns nothing until it hosts something', Servers::rate($build($s1)), 0);
    check('no GPU, no AI hosting', str_contains(err(fn () => Servers::host($uid, $s1, 'ai')), 'more GPU power'), true);
    Servers::host($uid, $s1, 'web');
    check('a 4-core server hosts 16 websites', [$offer($s1, 'web')['customers'], Servers::rate($build($s1))], [16, 70]);
    check('no bonus on a hard drive', $offer($s1, 'web')['bonuses'][0]['met'], false);
    Servers::take($uid, $s1, 'drive', 0);
    check('pulling the boot drive loses the system', [$build($s1)['os'], $build($s1)['app']], [null, null]);
    $give('ssd_1');
    Servers::fit($uid, $s1, 'ssd_1');
    Servers::installOs($uid, $s1, 'anvil');
    Servers::host($uid, $s1, 'web');
    check('an SSD earns 25% more', Servers::rate($build($s1)), 88);

    echo "Racking and cabling\n";
    foreach (['pdu' => 1, 'switch_mini' => 12] as $code => $u) {
        Db::transaction(fn () => Racks::mount($uid, $code, $rx, $ry, $u));
    }
    $give('chassis_1u');
    check('an empty chassis does not rack', str_contains(err(fn () => Db::transaction(fn () => Racks::mount($uid, 'chassis_1u', $rx, $ry))), 'Build the server'), true);
    check('a taken U is refused', str_contains(err(fn () => Servers::rack($uid, $s1, $rx, $ry, 1)), 'needs U1'), true);
    check('no rack there', err(fn () => Servers::rack($uid, $s1, 5, 8)), 'There’s no rack there.');
    Servers::rack($uid, $s1, $rx, $ry, 2);
    $dev = $id('Server-1');
    check('off the bench, into the rack', [$build($s1)['on_bench'], $build($s1)['device_id']], [false, $dev]);
    check('not twice', str_contains(err(fn () => Servers::rack($uid, $s1, $rx, $ry)), 'already in a rack'), true);
    check('its parts stay put while it’s racked', str_contains(err(fn () => Servers::take($uid, $s1, 'cpu')), 'in a rack'), true);
    $isp = $id('ISP-1');
    $sw = $id('SW-1');
    $pdu = $id('PDU-1');
    $give('copper', 3);
    $give('power', 3);
    check('data before power: up', Rules::connect($uid, 'copper', $dev, 'Eth0', $sw, 'Fa0/1')[0], 'up');
    check('the uplink needs the crossover', Rules::connect($uid, 'crossover', $sw, 'Fa0/8', $isp, 'LAN')[0], 'up');
    check('no power cable: it’s off', $gross(), 0.0);
    $before = Facility::all($uid)['garage']['load'];
    check('copper does not fit the power inlet', str_contains(err(fn () => Rules::connect($uid, 'copper', $dev, 'PWR', $sw, 'Fa0/2')), 'power port'), true);
    check('power runs inlet to outlet', Rules::connect($uid, 'power', $dev, 'PWR', $pdu, 'Out1')[0], 'up');
    check('online, through the switch’s 10%', $gross(), round(88 * 1.1, 2));
    check('it draws what its parts do', Facility::all($uid)['garage']['load'] - $before, Servers::stats($build($s1))['watts']);
    check('objective: online', Servers::reached($uid, 'online'), true);

    echo "Power cables carry no network\n";
    $s2 = Servers::start($uid, 'chassis_1u');
    foreach (['board_s2', 'cpu_s4', 'ram_8', 'hdd_1'] as $p) {
        $give($p);
        Servers::fit($uid, $s2, $p);
    }
    Servers::installOs($uid, $s2, 'anvil');
    Servers::host($uid, $s2, 'db');
    Servers::rack($uid, $s2, $rx, $ry);
    $dev2 = $id('Server-2');
    check('lands on the lowest free U', (int) Db::one('SELECT rack_u FROM devices WHERE id = ?', [$dev2])['rack_u'], 3);
    Rules::connect($uid, 'power', $dev2, 'PWR', $pdu, 'Out2');
    check('a server on the same PDU is not online by that', $gross(), round(88 * 1.1, 2));
    check('two inlets do not power each other', NetForge\Rules::linkProblem('power', ['role' => 'inlet'], ['role' => 'inlet']) !== null, true);

    echo "The desktop, later\n";
    Rules::connect($uid, 'copper', $dev2, 'Eth0', $sw, 'Fa0/2');
    $without = $gross();
    $give('pc');
    $pc = $id(Rules::place($uid, 'pc', 3, 2));
    check('placed but offline: no change', $gross(), $without);
    Rules::connect($uid, 'copper', $pc, 'Fa0', $sw, 'Fa0/3');
    $pcRate = (int) Db::one('SELECT income_per_sec r FROM item_types WHERE code = "pc"')['r'];
    check('a worked desktop lifts the servers 10%', $gross(), round($without * 1.1 + $pcRate * 1.1, 2));

    echo "Taking it back out\n";
    check('unplug it first', str_contains(err(fn () => Rules::pickUp($uid, $dev2)), 'Unplug'), true);
    foreach (Db::all('SELECT id FROM cables WHERE a_device_id = ? OR b_device_id = ?', [$dev2, $dev2]) as $c) {
        Rules::unplug($uid, (int) $c['id']);
    }
    $chassis = $has('chassis_1u');
    Rules::pickUp($uid, $dev2);
    check('it stays whole, on the shelf', [$build($s2)['device_id'], $build($s2)['app'], $has('chassis_1u')], [null, 'db', $chassis]);
    check('open it on the bench only', str_contains(err(fn () => Servers::take($uid, $s2, 'cpu')), 'on the workbench first'), true);
    Servers::bench($uid, $s2, true);
    Servers::scrap($uid, $s2);
    check('taken apart: every part back', [$has('chassis_1u'), $has('board_s2') > 0, $has('cpu_s4') > 0, count(Servers::builds($uid))], [$chassis + 1, true, true, 1]);

    echo "Names\n";
    Servers::rename($uid, $s1, '  Big   Bertha ');
    check('tidied, and on the map too', [$build($s1)['name'], (bool) Db::one('SELECT 1 FROM devices WHERE id = ? AND label = "Big Bertha"', [$dev])], ['Big Bertha', true]);
    check('no name already in use', str_contains(err(fn () => Servers::rename($uid, $s1, 'PDU-1')), 'already has that name'), true);
    check('no markup', str_contains(err(fn () => Servers::rename($uid, $s1, '<b>x')), '1 to 20'), true);

    echo "Someone else’s server\n";
    Db::exec('INSERT INTO users (username, email, password_hash, role, credits, level, location) VALUES (?, ?, "x", "student", 0, 1, "garage")', ["{$tag}_other", "{$tag}_other@netforge.test"]);
    $other = (int) Db::pdo()->lastInsertId();
    foreach (['scrap' => fn () => Servers::scrap($other, $s1), 'host' => fn () => Servers::host($other, $s1, 'web'), 'rename' => fn () => Servers::rename($other, $s1, 'Mine')] as $what => $fn) {
        check("can’t $what it", err($fn), 'That server isn’t there any more.');
    }

    echo "Bigger builds pay for themselves more slowly, and a server beats a laptop\n";
    $make = function (string $chassis, array $parts): array {
        $b = ['chassis' => $chassis, 'os' => 'anvil', 'boot' => 'drive:0', 'app' => null, 'name' => 'x', 'parts' => ['board' => null, 'cpu' => null, 'ram' => [], 'drive' => [], 'm2' => [], 'gpu' => []]];
        $cost = 0;
        foreach ($parts as $code => $n) {
            for ($i = 0; $i < $n; $i++) {
                $why = Servers::fitProblem($b, $code);
                if ($why !== null) {
                    throw new RuntimeException("$code: $why");
                }
                $p = Servers::catalogue()[$code];
                $kind = ($p['spec']['type'] ?? '') === 'nvme' ? 'm2' : $p['kind'];
                in_array($kind, ['board', 'cpu'], true) ? $b['parts'][$kind] = $code : $b['parts'][$kind][] = $code;
            }
        }
        return $b;
    };
    $cost = fn (string $chassis, array $parts) => $price($chassis) + array_sum(array_map(fn ($c, $n) => $price($c) * $n, array_keys($parts), $parts));
    $best = fn (array $b) => max(array_column(Servers::offers($b), 'rate'));
    $last = 0;
    foreach ([
        'small 1U'  => ['chassis_1u', ['board_s2' => 1, 'cpu_s4' => 1, 'ram_8' => 1, 'hdd_1' => 1]],
        '8-core 1U' => ['chassis_1u', ['board_s4' => 1, 'cpu_s8' => 1, 'ram_8' => 4, 'ssd_1' => 1]],
        '16-core'   => ['chassis_1u', ['board_s4' => 1, 'cpu_s16' => 1, 'ram_32' => 2, 'ssd_1' => 1]],
        '32-core'   => ['chassis_2u', ['board_s8' => 1, 'cpu_s32' => 1, 'ram_64' => 4, 'nvme_1' => 1]],
        '64-core'   => ['chassis_2u', ['board_s8' => 1, 'cpu_s64' => 1, 'ram_128' => 8, 'nvme_1' => 1]],
        'AI 4U'     => ['chassis_4u', ['board_s8' => 1, 'cpu_s32' => 1, 'ram_64' => 8, 'nvme_4' => 1, 'gpu_big' => 4]],
    ] as $name => [$chassis, $parts]) {
        $b = $make($chassis, $parts);
        [$c, $r] = [$cost($chassis, $parts), $best($b)];
        $back = (int) round($c / $r);
        printf("        %-10s %12s credits, %6s/s, pays back in %d s\n", $name, number_format($c), number_format($r), $back);
        check("$name: sane payback, slower than the one before", $back >= 100 && $back <= 6000 && $back > $last * 0.8, true);
        $last = $back;
    }
    foreach (['bundle_start', 'bundle_server', 'bundle_mid', 'bundle_rack'] as $code) {
        $inside = 0;
        foreach (json_decode(Db::one('SELECT spec FROM item_types WHERE code = ?', [$code])['spec'], true) as $c => $n) {
            $pack = Db::one('SELECT price, quantity FROM shop_items WHERE item_code = ? AND seller IS NULL ORDER BY quantity LIMIT 1', [$c]);
            $inside += $pack['price'] / $pack['quantity'] * $n;
        }
        check("$code is cheaper than its parts", $price($code) < $inside, true);
    }

    echo "The client state, and the garage change for existing students\n";
    $st = GameState::load($uid);
    $mine = $st['workshop']['builds'][0];
    check('one entry per slot', [count($mine['parts']['ram']), count($mine['parts']['drive']), $mine['power'], $mine['network']], [2, 4, true, true]);
    $d = array_column($st['devices'], null, 'id')[$dev];
    check('the device knows its build', [$d['build'], $d['rate'], $d['plugged']], [$s1, 88, true]);
    Db::exec('UPDATE users SET map_version = 4 WHERE id = ?', [$uid]);
    Db::exec('INSERT INTO devices (user_id, item_code, label, location, tile_x, tile_y) VALUES (?, "desk_fan", "FAN-9", "garage", ?, ?)', [$uid, $rx, $ry + 1]);
    MapMigration::run($uid);
    check('a fan where the rack stands goes to the inventory', [$has('desk_fan'), (bool) Db::one('SELECT 1 FROM devices WHERE user_id = ? AND label = "FAN-9"', [$uid])], [1, false]);
    check('the rack’s own gear stays', [$id('PDU-1'), $id('SW-1'), $id('Big Bertha')], [$pdu, $sw, $dev]);
} finally {
    Db::exec('DELETE FROM users WHERE id = ?', [$uid]);
    if (isset($other)) {
        Db::exec('DELETE FROM users WHERE id = ?', [$other]);
    }
}

echo "\n$passed passed, $failed failed\n";
exit($failed ? 1 : 0);
