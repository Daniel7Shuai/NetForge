<?php
declare(strict_types=1);

// Run: php tests/StaffTest.php   (needs the netforge database with schema_staff.sql)
// Hiring from resumes, desktops that need someone at them, what each role does and what it costs.
// Makes its own student and removes it after.

require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\Facility;
use NetForge\GameError;
use NetForge\Progress\Income;
use NetForge\Staff;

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
Db::exec('INSERT INTO users (username, email, password_hash, role, credits, level, location) VALUES (?, ?, ?, "student", 1000, 9, "garage")',
    ["{$tag}_staff", "{$tag}_staff@netforge.test", password_hash('x-password-1', PASSWORD_DEFAULT)]);
$uid = (int) Db::pdo()->lastInsertId();
$dev = function (string $code, string $loc, int $x, int $y, string $label) use ($uid): int {
    Db::exec('INSERT INTO devices (user_id, item_code, label, location, tile_x, tile_y) VALUES (?, ?, ?, ?, ?, ?)', [$uid, $code, $label, $loc, $x, $y]);
    return (int) Db::pdo()->lastInsertId();
};
$link = fn (int $a, string $ap, int $b, string $bp) => Db::exec(
    'INSERT INTO cables (user_id, cable_code, a_device_id, a_port, b_device_id, b_port, status) VALUES (?, "copper", ?, ?, ?, ?, "up")', [$uid, $a, $ap, $b, $bp]);
$staff = function (string $role, int $level, int $pct, string $loc) use ($uid): int {
    Db::exec('INSERT INTO staff (user_id, name, role, level, salary_pct, location, resume) VALUES (?, ?, ?, ?, ?, ?, "{}")', [$uid, "T $role", $role, $level, $pct, $loc]);
    return (int) Db::pdo()->lastInsertId();
};
$earns = fn (int $id) => round(Income::summary($uid)['byDevice'][$id] ?? 0.0, 2);
$rack = function (string $loc, int $x, int $y, string $label) use ($uid, $dev): int { // a server in a powered rack
    $id = $dev('server', $loc, $x, $y, $label);
    Db::exec('UPDATE devices SET rack_u = 1 WHERE id = ?', [$id]);
    $pdu = $dev('pdu', $loc, $x, $y, "PDU-$label");
    Db::exec('UPDATE devices SET rack_u = 12 WHERE id = ?', [$pdu]);
    Db::exec('INSERT INTO cables (user_id, cable_code, a_device_id, a_port, b_device_id, b_port, status) VALUES (?, "power", ?, "PWR", ?, "Out1", "up")', [$uid, $id, $pdu]);
    return $id;
};
$pcRate = (int) Db::one('SELECT income_per_sec r FROM item_types WHERE code = "server"')['r'];

try {
    echo "Resumes\n";
    $cands = Staff::candidates($uid);
    check('three resumes are waiting', count($cands), 3);
    $roles = [];
    for ($k = 0; $k < 12; $k++) { // turn them all down a few times: no desk workers any more
        foreach (Staff::candidates($uid) as $c) {
            $roles[] = $c['role'];
            Staff::reject($uid, $c['id']);
        }
    }
    check('no desk workers among them', in_array('earner', $roles, true), false);
    $cands = Staff::candidates($uid);
    check('each says what they do and what they cost', $cands[0]['does'] !== '' && str_contains($cands[0]['costs'], '%'), true);
    check('no hiring in the garage', str_contains(err(fn () => Staff::hire($uid, $cands[0]['id'])), 'office or the datacentre'), true);
    Staff::reject($uid, $cands[0]['id']);
    check('a rejected resume is replaced', [count(Staff::candidates($uid)), in_array($cands[0]['id'], array_column(Staff::candidates($uid), 'id'), true)], [3, false]);
    Db::exec('UPDATE users SET location = "office" WHERE id = ?', [$uid]);
    $hire = Staff::candidates($uid)[0];
    Staff::hire($uid, $hire['id']);
    check('hiring in the office adds them to the team', array_column(Staff::team($uid), 'name'), [$hire['name']]);
    check('and a new resume arrives', count(Staff::candidates($uid)), 3);
    Db::exec('DELETE FROM staff WHERE user_id = ?', [$uid]);

    echo "Servers in racks earn\n";
    $gIsp = $dev('isp_box', 'garage', 10, 1, 'ISP-G');
    $gPc1 = $rack('garage', 9, 9, 'SRV-G');
    $link($gIsp, 'LAN', $gPc1, 'Eth0');
    check('a racked garage server earns', $earns($gPc1), (float) $pcRate);
    $oIsp = $dev('isp_box', 'office', 14, 1, 'ISP-O');
    $oPc = $rack('office', 20, 9, 'SRV-O');
    $link($oIsp, 'LAN', $oPc, 'Eth0');
    check('so does one in the office, with no one hired', $earns($oPc), (float) $pcRate);

    echo "The other roles\n";
    $a = $staff('admin', 2, 50, 'office');
    check('a level-2 admin lifts the office 6%', $earns($oPc), round($pcRate * 1.06, 2));
    check('and takes half of what they add', round(Income::summary($uid)['pay'][$a], 2), round($pcRate * 0.06 * 0.5, 2));
    check('the admin does nothing for the garage', $earns($gPc1), (float) $pcRate);
    $tempBefore = Facility::all($uid)['office']['temp'];
    $t = $staff('technician', 3, 3, 'office');
    check('a technician cools the office', Facility::all($uid)['office']['temp'] < $tempBefore, true);
    check('for 3% of the office’s income', round(Income::summary($uid)['pay'][$t], 2), round($pcRate * 1.06 * 0.03, 2));
    $shieldBefore = Income::shield($uid);
    $staff('security', 2, 2, 'office');
    check('a level-2 analyst blocks 10% more of an attack', Income::shield($uid) - $shieldBefore, 10);
    $sum = Income::summary($uid);
    check('salaries come off what you take home', round($sum['perSec'], 2), round($sum['gross'] - $sum['bill'] - $sum['salaries'], 2));

    echo "Room for staff\n";
    for ($i = Db::one('SELECT COUNT(*) n FROM staff WHERE user_id = ? AND location = "office"', [$uid])['n']; $i < Staff::PLACES['office']; $i++) {
        $staff('security', 1, 1, 'office');
    }
    check('a full office refuses another hire', str_contains(err(fn () => Staff::hire($uid, Staff::candidates($uid)[0]['id'])), 'full'), true);
    Staff::fire($uid, $a);
    check('letting someone go frees a place', count(array_filter(Staff::team($uid), fn ($s) => $s['location'] === 'office')), Staff::PLACES['office'] - 1);

    echo "Staff per place\n";
    check('none in the garage, 5 in the office, 10 in the datacentre', [Staff::PLACES['garage'] ?? 0, Staff::PLACES['office'], Staff::PLACES['datacentre']], [0, 5, 10]);

    echo "Principal abilities\n";
    Db::exec('DELETE FROM staff WHERE user_id = ?', [$uid]);
    $junior = $staff('admin', 4, 50, 'office');
    check('below principal: no ability', Staff::row(Db::one('SELECT * FROM staff WHERE id = ?', [$junior]))['ability'], null);
    check('and nothing to use', str_contains(err(fn () => Staff::useAbility($uid, $junior)), 'Only principals'), true);
    $admin = $staff('admin', 5, 50, 'office');
    check('a principal admin has Rush hour, ready', array_intersect_key(Staff::row(Db::one('SELECT * FROM staff WHERE id = ?', [$admin]))['ability'], ['name' => 1, 'ready' => 1]), ['name' => 'Rush hour', 'ready' => true]);
    $before = $earns($oPc);
    $garage = $earns($gPc1);
    Staff::useAbility($uid, $admin);
    check('rush hour doubles the office', round($earns($oPc) / $before, 2), 2.0);
    check('and only the office', $earns($gPc1), $garage);
    check('once a week', str_contains(err(fn () => Staff::useAbility($uid, $admin)), 'again in 7 days'), true);
    $tech = $staff('technician', 5, 3, 'office');
    Db::exec('UPDATE users SET credits = 0 WHERE id = ?', [$uid]);
    for ($i = 0; $i < 40; $i++) { $dev('gpu_rig_pro', 'office', 1 + $i % 20, 14 + intdiv($i, 20), "HOT-$i"); }
    check('the office is hot and slowed down', Facility::all($uid)['office']['heatFactor'] < 1, true);
    Staff::useAbility($uid, $tech);
    check('emergency cooling: no heat slowdown', Facility::all($uid)['office']['heatFactor'], 1.0);
    $sec = $staff('security', 5, 2, 'office');
    check('a security principal saves the streak by itself', [Staff::row(Db::one('SELECT * FROM staff WHERE id = ?', [$sec]))['ability']['auto'], str_contains(err(fn () => Staff::useAbility($uid, $sec)), 'works by itself')], [true, true]);

    echo "Streak saver\n";
    $qid = (int) Db::one('SELECT id FROM questions LIMIT 1')['id'];
    foreach ([2, 3, 4] as $ago) {
        Db::exec('INSERT INTO attempts (user_id, question_id, mode, correct, rating_before, rating_after, credits, xp, seconds, created_at) VALUES (?, ?, "lesson", 1, 800, 810, 0, 0, 5, NOW() - INTERVAL ? DAY)', [$uid, $qid, $ago]);
    }
    check('missed yesterday: the streak is gone', \NetForge\Progress\Badges::streak($uid, true)['current'], 0);
    check('the principal covers it', \NetForge\Progress\Streak::protect($uid) !== null, true);
    check('and the streak is back, yesterday counted', \NetForge\Progress\Badges::streak($uid, true)['current'], 4);
    Db::exec('DELETE FROM streak_saves WHERE user_id = ?', [$uid]);
    check('only once a week', \NetForge\Progress\Streak::protect($uid), null);
} finally {
    Db::exec('DELETE FROM users WHERE id = ?', [$uid]);
}

echo "\n$passed passed, $failed failed\n";
exit($failed ? 1 : 0);
