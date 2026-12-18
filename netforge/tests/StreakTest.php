<?php
declare(strict_types=1);

// Run: php tests/StreakTest.php   (needs the netforge database with schema_workplace.sql)
// The learning streak's rewards: a 7-day cycle, paid once a day on the first correct answer.
// Makes its own student and removes it after.

require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\Progress\Streak;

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
Db::exec('INSERT INTO users (username, email, password_hash, role, credits, xp) VALUES (?, ?, ?, "student", 0, 0)',
    ["{$tag}_streak", "{$tag}_streak@netforge.test", password_hash('x-password-1', PASSWORD_DEFAULT)]);
$uid = (int) Db::pdo()->lastInsertId();
$qid = (int) Db::one('SELECT id FROM questions LIMIT 1')['id'];
$learned = fn (int $daysAgo) => Db::exec('INSERT INTO attempts (user_id, question_id, mode, correct, rating_before, rating_after, credits, xp, seconds, created_at) VALUES (?, ?, "lesson", 1, 800, 810, 0, 0, 5, NOW() - INTERVAL ? DAY)', [$uid, $qid, $daysAgo]);
$credits = fn () => (int) Db::one('SELECT credits FROM users WHERE id = ?', [$uid])['credits'];

try {
    echo "The cycle\n";
    check('day 1 to 7, then a new week', array_map([Streak::class, 'dayOf'], [0, 1, 6, 7, 8, 14, 15]), [1, 1, 6, 7, 1, 7, 1]);
    check('nothing learned yet: today would be day 1', Streak::week($uid)['today'], 1);
    check('no reward without a correct answer today', Streak::reward($uid), null);

    echo "Paying out\n";
    $learned(0);
    $p = Streak::reward($uid);
    check('first correct answer today pays day 1', [$p['day'] ?? null, $p['credits'] ?? null, $p['xp'] ?? null], [1, Streak::DAYS[1][1], Streak::DAYS[1][2]]);
    check('the credits arrive', $credits(), Streak::DAYS[1][1]);
    check('only once a day', Streak::reward($uid), null);
    check('the week shows today as collected', [Streak::week($uid)['today'], Streak::week($uid)['claimed']], [1, true]);

    echo "A week in\n";
    Db::exec('DELETE FROM streak_rewards WHERE user_id = ?', [$uid]);
    for ($d = 1; $d <= 6; $d++) {
        $learned($d);
    }
    $p = Streak::reward($uid);
    check('the 7th day in a row pays the big one', [$p['day'] ?? null, $p['xp'] ?? null], [7, Streak::DAYS[7][2]]);
    check('day 7 is at least its floor', ($p['credits'] ?? 0) >= Streak::DAYS[7][1], true);
    check('the log says so', str_contains((string) Db::one('SELECT message FROM event_log WHERE user_id = ? ORDER BY id DESC LIMIT 1', [$uid])['message'], 'day 7 of 7'), true);

    echo "Prizes grow with income\n";
    $w = Streak::week($uid);
    check('each day is worth more than the one before', array_map(fn ($a, $b) => $b['credits'] > $a['credits'], array_slice($w['days'], 0, 6), array_slice($w['days'], 1)), array_fill(0, 6, true));
} finally {
    Db::exec('DELETE FROM users WHERE id = ?', [$uid]);
}

echo "\n$passed passed, $failed failed\n";
exit($failed ? 1 : 0);
