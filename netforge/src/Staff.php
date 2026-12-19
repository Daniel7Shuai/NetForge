<?php
declare(strict_types=1);

namespace NetForge;

/**
 * Staff you hire in the office or datacentre. Resumes arrive three at a time; hire or reject each.
 *
 * Roles, by level 1 (junior) to 5 (principal):
 *  - admin: everything in their place earns 3% more per level. Salary: salary_pct of what they add.
 *  - technician: the gear in their place runs 6% cooler per level. Salary: salary_pct of the place's income.
 *  - security: blocks 5% per level of what an attack takes. Salary: salary_pct of all your income.
 */
final class Staff
{
    public const PLACES = ['office' => 5, 'datacentre' => 10]; // where you can hire, and how many fit (none in the garage)
    public const POOL = 3;
    public const ROLES = [
        'admin' => 'Network admin',
        'technician' => 'Datacentre technician',
        'security' => 'Security analyst',
    ];
    public const LEVELS = [1 => 'Junior', 2 => 'Associate', 3 => 'Mid-level', 4 => 'Senior', 5 => 'Principal'];

    /** Principals (level 5) have an ability they can use once a week. Security's works by itself. */
    public const PRINCIPAL = 5;
    public const ABILITIES = [
        'security' => ['name' => 'Streak saver', 'does' => 'Once a week, a day you miss doesn’t break your learning streak. It works by itself.'],
        'admin' => ['name' => 'Rush hour', 'does' => 'Once a week: everything in their place earns double for 30 minutes.', 'buff' => 'rush', 'minutes' => 30],
        'technician' => ['name' => 'Emergency cooling', 'does' => 'Once a week: their place doesn’t slow down from heat for 6 hours.', 'buff' => 'cool', 'minutes' => 360],
    ];
    public const WEEK = 7 * 24 * 3600;

    /* ---------- what each one does ---------- */

    public static function adminBoost(int $level): int { return 3 * $level; }
    public static function techCut(int $level): int { return 6 * $level; }
    public static function shield(int $level): int { return 5 * $level; }

    /** One line on what they do and what they cost, for the resume and the team list. */
    public static function effect(string $role, int $level, int $pct): array
    {
        return match ($role) {
            'admin' => ['Everything in their place earns ' . self::adminBoost($level) . '% more', "Takes $pct% of what they add"],
            'technician' => ['The gear in their place runs ' . self::techCut($level) . '% cooler', "Takes $pct% of their place’s income"],
            'security' => ['Blocks ' . self::shield($level) . '% of what an attack takes', "Takes $pct% of all your income"],
        };
    }

    /* ---------- resumes ---------- */

    private const FIRST = ['Aisha', 'Ben', 'Chen', 'Dara', 'Eli', 'Farah', 'Gus', 'Hana', 'Ivan', 'Jade', 'Kai', 'Lena', 'Maya', 'Nico', 'Omar', 'Priya', 'Quinn', 'Rosa', 'Sam', 'Tariq', 'Uma', 'Vik', 'Wren', 'Yusuf', 'Zoe'];
    private const LAST = ['Abdullah', 'Brooks', 'Chua', 'Davies', 'Eng', 'Fernandes', 'Goh', 'Hassan', 'Ito', 'Jansen', 'Kaur', 'Lim', 'Morales', 'Nair', 'Okafor', 'Petrov', 'Rahman', 'Silva', 'Tan', 'Wong'];
    private const FIRMS = ['Telstar Networks', 'Bluewave ISP', 'Cobalt Hosting', 'Meridian Bank', 'Northgate University', 'Pixel Forge Studios', 'Harbour Health', 'Skyline Retail', 'the city council', 'a startup that ran out of money'];
    private const CERTS = [
        'admin' => ['CCNA', 'CCNP Enterprise', 'CompTIA Network+'],
        'technician' => ['CompTIA Server+', 'CDCP (Data Centre Professional)', 'BICSI Installer'],
        'security' => ['CompTIA Security+', 'CCNA CyberOps', 'CEH'],
    ];
    private const SKILLS = [
        'admin' => ['Routing and switching', 'VLANs and subnetting', 'Cisco IOS', 'Network monitoring'],
        'technician' => ['Rack and stack', 'Cable management', 'Cooling and airflow', 'Power and UPS maintenance'],
        'security' => ['Firewall rules', 'Phishing awareness training', 'Log analysis', 'Incident response'],
    ];

    /** A random candidate: role, level (juniors are common, principals rare) and what they'll ask for. */
    public static function generate(?string $role = null): array
    {
        $role ??= array_rand(self::ROLES);
        $roll = random_int(1, 100);
        $level = $roll <= 35 ? 1 : ($roll <= 65 ? 2 : ($roll <= 85 ? 3 : ($roll <= 95 ? 4 : 5)));
        $pct = $role === 'admin'
            ? max(40, min(62, 50 + ($level - 3) * 3 + random_int(-6, 6)))   // about half of what they bring in
            : max(1, min(6, $level + random_int(0, 1)));                    // a share of income
        $pick = fn (array $a, int $n) => array_slice((function () use ($a) { shuffle($a); return $a; })(), 0, $n);
        $resume = [
            'years' => $level * 2 + random_int(0, 2),
            'previous' => self::FIRMS[array_rand(self::FIRMS)],
            'certs' => $pick(self::CERTS[$role], min(3, max(1, intdiv($level + 1, 2)))),
            'skills' => $pick(self::SKILLS[$role], 3),
        ];
        return ['name' => self::FIRST[array_rand(self::FIRST)] . ' ' . self::LAST[array_rand(self::LAST)],
            'role' => $role, 'level' => $level, 'salary_pct' => $pct, 'resume' => $resume];
    }

    /** The resumes waiting, topped up to three. */
    public static function candidates(int $userId): array
    {
        $roles = array_column(Db::all('SELECT role FROM staff_candidates WHERE user_id = ?', [$userId]), 'role');
        for ($i = count($roles); $i < self::POOL; $i++) {
            $roles[] = self::add($userId);
        }
        return array_map([self::class, 'row'], Db::all('SELECT * FROM staff_candidates WHERE user_id = ? ORDER BY id', [$userId]));
    }

    private static function add(int $userId, ?string $role = null): string
    {
        $c = self::generate($role);
        Db::exec('INSERT INTO staff_candidates (user_id, name, role, level, salary_pct, resume) VALUES (?, ?, ?, ?, ?, ?)',
            [$userId, $c['name'], $c['role'], $c['level'], $c['salary_pct'], json_encode($c['resume'])]);
        return $c['role'];
    }

    /** A candidate or staff row, ready for the client. */
    public static function row(array $r): array
    {
        [$does, $costs] = self::effect($r['role'], (int) $r['level'], (int) $r['salary_pct']);
        return ['id' => (int) $r['id'], 'name' => $r['name'], 'role' => $r['role'], 'roleName' => self::ROLES[$r['role']],
            'level' => (int) $r['level'], 'levelName' => self::LEVELS[(int) $r['level']], 'salaryPct' => (int) $r['salary_pct'],
            'does' => $does, 'costs' => $costs, 'resume' => json_decode((string) $r['resume'], true) ?: [],
            'location' => $r['location'] ?? null, 'ability' => self::ability($r)];
    }

    /** A principal's weekly ability: what it is, and when it's ready again. Null below principal. */
    public static function ability(array $r): ?array
    {
        if ((int) $r['level'] < self::PRINCIPAL || !isset(self::ABILITIES[$r['role']])) {
            return null;
        }
        $a = self::ABILITIES[$r['role']];
        $used = isset($r['ability_used_at']) ? strtotime((string) $r['ability_used_at']) : null;
        $wait = $used === null ? 0 : max(0, $used + self::WEEK - time());
        return ['name' => $a['name'], 'does' => $a['does'], 'auto' => !isset($a['buff']), 'ready' => $wait === 0, 'readyIn' => $wait];
    }

    /** Uses a principal admin's or technician's ability for their place. */
    public static function useAbility(int $userId, int $staffId): string
    {
        return Db::transaction(function () use ($userId, $staffId): string {
            $s = Db::one('SELECT * FROM staff WHERE id = ? AND user_id = ? FOR UPDATE', [$staffId, $userId]);
            if ($s === null) {
                throw new GameError('They don’t work for you.');
            }
            $a = self::ability($s);
            if ($a === null || $a['auto']) {
                throw new GameError($a === null ? 'Only principals have an ability.' : sprintf('%s works by itself.', $a['name']));
            }
            if (!$a['ready']) {
                throw new GameError(sprintf('%s can use %s again in %s.', $s['name'], $a['name'], self::waitText($a['readyIn'])));
            }
            $def = self::ABILITIES[$s['role']];
            Db::exec('UPDATE staff SET ability_used_at = NOW() WHERE id = ?', [$staffId]);
            Db::exec('REPLACE INTO user_buffs (user_id, kind, pct, expires_at) VALUES (?, ?, 100, NOW() + INTERVAL ? MINUTE)',
                [$userId, $def['buff'] . ':' . $s['location'], $def['minutes']]);
            $msg = sprintf('%s used %s in the %s.', $s['name'], $a['name'], strtolower(Layout::location($s['location'])['name']));
            Rules::log($userId, 'ok', $msg . ' ' . $def['does']);
            return $msg;
        });
    }

    /** Active principal abilities: kind => place => seconds left ("rush" doubles income, "cool" stops heat slowing a place). */
    public static function buffs(int $userId): array
    {
        $out = ['rush' => [], 'cool' => []];
        foreach (Db::all('SELECT kind, TIMESTAMPDIFF(SECOND, NOW(), expires_at) secs FROM user_buffs WHERE user_id = ? AND expires_at > NOW() AND (kind LIKE "rush:%" OR kind LIKE "cool:%")', [$userId]) as $b) {
            [$kind, $loc] = explode(':', $b['kind'], 2);
            $out[$kind][$loc] = (int) $b['secs'];
        }
        return $out;
    }

    public static function waitText(int $secs): string
    {
        return $secs >= 86400 ? sprintf('%d day%s', $d = (int) ceil($secs / 86400), $d === 1 ? '' : 's') : sprintf('%d hour%s', $h = max(1, (int) ceil($secs / 3600)), $h === 1 ? '' : 's');
    }

    /* ---------- hiring ---------- */

    public static function hire(int $userId, int $candidateId): string
    {
        return Db::transaction(function () use ($userId, $candidateId): string {
            $loc = Db::one('SELECT location FROM users WHERE id = ? FOR UPDATE', [$userId])['location'];
            if (!isset(self::PLACES[$loc])) {
                throw new GameError('You can only hire in the office or the datacentre. Lease one first, then go there.');
            }
            $c = Db::one('SELECT * FROM staff_candidates WHERE id = ? AND user_id = ?', [$candidateId, $userId]);
            if ($c === null) {
                throw new GameError('That resume isn’t on your desk any more.');
            }
            $count = (int) Db::one('SELECT COUNT(*) n FROM staff WHERE user_id = ? AND location = ?', [$userId, $loc])['n'];
            if ($count >= self::PLACES[$loc]) {
                throw new GameError(sprintf('The %s is full: %d staff at most. Let someone go first, or hire in the other place.', strtolower(Layout::location($loc)['name']), self::PLACES[$loc]));
            }
            Db::exec('INSERT INTO staff (user_id, name, role, level, salary_pct, location, resume) VALUES (?, ?, ?, ?, ?, ?, ?)',
                [$userId, $c['name'], $c['role'], $c['level'], $c['salary_pct'], $loc, $c['resume']]);
            Db::exec('DELETE FROM staff_candidates WHERE id = ?', [$candidateId]);
            self::candidates($userId); // a new resume arrives
            $msg = sprintf('Hired %s, %s %s, in the %s.', $c['name'], strtolower(self::LEVELS[(int) $c['level']]), strtolower(self::ROLES[$c['role']]), strtolower(Layout::location($loc)['name']));
            Rules::log($userId, 'ok', $msg);
            return $msg;
        });
    }

    public static function reject(int $userId, int $candidateId): void
    {
        Db::transaction(function () use ($userId, $candidateId): void {
            if (Db::exec('DELETE FROM staff_candidates WHERE id = ? AND user_id = ?', [$candidateId, $userId]) === 0) {
                throw new GameError('That resume isn’t on your desk any more.');
            }
            self::candidates($userId); // a new resume arrives
        });
    }

    public static function fire(int $userId, int $staffId): void
    {
        $s = Db::one('SELECT name FROM staff WHERE id = ? AND user_id = ?', [$staffId, $userId]);
        if ($s === null) {
            throw new GameError('They don’t work for you.');
        }
        Db::exec('DELETE FROM staff WHERE id = ?', [$staffId]);
        Rules::log($userId, 'info', sprintf('%s has left.', $s['name']));
    }

    /** Everyone working for you, all places. */
    public static function team(int $userId): array
    {
        return Db::gearMemo("team:$userId", fn () => Db::all('SELECT * FROM staff WHERE user_id = ? ORDER BY location, role, level DESC, id', [$userId]));
    }

    /** Admin boosts per place: place => list of [boost %, salary %]. */
    public static function admins(int $userId): array
    {
        $out = [];
        foreach (self::team($userId) as $s) {
            if ($s['role'] === 'admin') {
                $out[$s['location']][] = ['id' => (int) $s['id'], 'boost' => self::adminBoost((int) $s['level']), 'pct' => (int) $s['salary_pct']];
            }
        }
        return $out;
    }

    /** How much cooler technicians make each place, in %. */
    public static function heatCut(int $userId): array
    {
        $out = [];
        foreach (self::team($userId) as $s) {
            if ($s['role'] === 'technician') {
                $out[$s['location']] = ($out[$s['location']] ?? 0) + self::techCut((int) $s['level']);
            }
        }
        return $out;
    }

    /** Percent of an attack's damage blocked by security analysts. */
    public static function shieldPct(int $userId): int
    {
        $n = 0;
        foreach (self::team($userId) as $s) {
            $n += $s['role'] === 'security' ? self::shield((int) $s['level']) : 0;
        }
        return $n;
    }
}
