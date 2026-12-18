<?php
declare(strict_types=1);

// Run: php tests/PlaythroughTest.php   (needs the netforge database)
// Things a full playthrough as a new student turned up: the garage start, what a wrong first
// cable teaches, and a first desktop PC that fits the workbench. Makes its own student and removes it after.

require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\Rules;
use NetForge\Starter;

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
Db::exec('INSERT INTO users (username, email, password_hash, role, credits, level, location) VALUES (?, ?, ?, "student", 5000, 3, "garage")',
    ["{$tag}_play", "{$tag}_play@netforge.test", password_hash('x-password-1', PASSWORD_DEFAULT)]);
$uid = (int) Db::pdo()->lastInsertId();
$give = fn (string $code, int $n = 1) => Rules::giveItem($uid, $code, $n);
$id = fn (string $label) => (int) Db::one('SELECT id FROM devices WHERE user_id = ? AND label = ?', [$uid, $label])['id'];

try {
    echo "The garage start\n";
    Starter::give($uid);
    $isp = (int) Db::one('SELECT id FROM devices WHERE user_id = ? AND item_code = "isp_box"', [$uid])['id'];
    check('the garage has its ISP box', $isp > 0, true);
    check('no laptop any more', Db::one('SELECT 1 x FROM inventory WHERE user_id = ? AND item_code = "laptop"', [$uid]), null);
    check('a desk computer for console cables', Db::one('SELECT tile_x, tile_y FROM devices WHERE user_id = ? AND item_code = "desk_pc"', [$uid]), ['tile_x' => 8, 'tile_y' => 2]);
    check('and a rack of their own at the back of the garage', Db::one('SELECT item_code, tile_x, tile_y FROM user_furniture WHERE user_id = ?', [$uid]), ['item_code' => 'server_rack', 'tile_x' => 9, 'tile_y' => 9]);

    echo "A wrong first cable\n";
    $give('home_router');
    $give('copper', 3);
    $router = $id(Rules::place($uid, 'home_router', 10, 2));
    [$status, $message] = Rules::connect($uid, 'copper', $isp, 'LAN', $router, 'LAN1');
    check('ISP box into a router LAN port: the link stays down', $status, 'down');
    check('and the message points at the WAN port, not a crossover', str_contains($message, 'WAN port') && !str_contains($message, 'crossover'), true);
    $cable = (int) Db::one('SELECT id FROM cables WHERE user_id = ?', [$uid])['id'];
    Rules::unplug($uid, $cable);
    [$status] = Rules::connect($uid, 'copper', $isp, 'LAN', $router, 'WAN');
    check('into the WAN port it comes up', $status, 'up');
    check('a crossover between switch-style ports still says so', str_contains((string) Rules::linkProblem('copper', ['kind' => 'copper', 'role' => 'mdix'], ['kind' => 'copper', 'role' => 'mdix']), 'crossover'), true);

    echo "The console cable goes into the desk computer\n";
    $give('console');
    $pc = (int) Db::one('SELECT id FROM devices WHERE user_id = ? AND item_code = "desk_pc"', [$uid])['id'];
    $give('router');
    $cisco = $id(Rules::place($uid, 'router', 11, 2));
    Rules::connect($uid, 'console', $pc, 'Con0', $cisco, 'Con0');
    check('the router is reached from the desk computer', \NetForge\Cli::link($uid, $cisco)[0]['item_code'] ?? null, 'desk_pc');
    check('desktops and laptops aren’t sold', Db::one('SELECT 1 x FROM shop_items WHERE item_code IN ("laptop", "pc", "work_laptop", "desk_kit")'), null);
} finally {
    Db::exec('DELETE FROM users WHERE id = ?', [$uid]);
}

echo "\n$passed passed, $failed failed\n";
exit($failed ? 1 : 0);
