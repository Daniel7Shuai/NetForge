<?php
declare(strict_types=1);

namespace NetForge\Progress;

use NetForge\Db;
use NetForge\Money;
use NetForge\Rules;

/**
 * Rewards for the daily learning streak: a 7-day cycle that starts again after day 7.
 * The first correct answer of each day pays that day's prize. Credits are minutes of the
 * student's own income (with a floor for new players), so the prize matters at every stage.
 */
final class Streak
{
    /** Streak day => [minutes of income, at least this many credits, XP]. */
    public const DAYS = [
        1 => [10, 500, 25],
        2 => [15, 800, 35],
        3 => [20, 1200, 50],
        4 => [30, 1600, 60],
        5 => [45, 2000, 75],
        6 => [60, 2500, 100],
        7 => [180, 8000, 250],
    ];

    /** Where a streak of $current days sits in the 7-day cycle (1 to 7). */
    public static function dayOf(int $current): int
    {
        return $current < 1 ? 1 : ($current - 1) % 7 + 1;
    }

    /** Every day's prize at the student's current income, and which day is today's. */
    public static function week(int $userId): array
    {
        $s = Badges::streak($userId);
        $claimed = Db::one('SELECT streak_day FROM streak_rewards WHERE user_id = ? AND day = CURDATE()', [$userId]);
        $today = $claimed ? (int) $claimed['streak_day'] : self::dayOf($s['today'] ? $s['current'] : $s['current'] + 1);
        $perSec = Income::summary($userId)['perSec'];
        $days = [];
        foreach (self::DAYS as $day => $_) {
            $days[] = self::prize($perSec, $day);
        }
        return ['today' => $today, 'claimed' => $claimed !== null, 'days' => $days];
    }

    /** Pays today's prize after a correct answer, once a day. Returns it, or null if already paid. */
    public static function reward(int $userId): ?array
    {
        if (Db::one('SELECT 1 FROM streak_rewards WHERE user_id = ? AND day = CURDATE()', [$userId])) {
            return null;
        }
        $s = Badges::streak($userId, true);
        if (!$s['today']) {
            return null;
        }
        $p = self::prize(Income::summary($userId)['perSec'], self::dayOf($s['current']));
        return Db::transaction(function () use ($userId, $p): ?array {
            if (!Db::exec('INSERT IGNORE INTO streak_rewards (user_id, day, streak_day, credits, xp) VALUES (?, CURDATE(), ?, ?, ?)', [$userId, $p['day'], $p['credits'], $p['xp']])) {
                return null;
            }
            Db::exec('UPDATE users SET credits = credits + ? WHERE id = ?', [$p['credits'], $userId]);
            Rules::addXp($userId, $p['xp']);
            $next = $p['day'] === 7 ? 'A full week! The streak starts a new week tomorrow.' : sprintf('Come back tomorrow for day %d.', $p['day'] + 1);
            Rules::log($userId, 'ok', sprintf('Learning streak, day %d of 7: +%s credits, +%d XP. %s', $p['day'], Money::short($p['credits']), $p['xp'], $next));
            return $p;
        });
    }

    private static function prize(float $perSec, int $day): array
    {
        [$minutes, $floor, $xp] = self::DAYS[$day];
        return ['day' => $day, 'credits' => max($floor, (int) round($perSec * 60 * $minutes)), 'xp' => $xp];
    }
}
