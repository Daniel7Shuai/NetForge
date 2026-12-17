<?php
declare(strict_types=1);

namespace NetForge;

use NetForge\Progress\Income;

/**
 * Servers built by hand. Parts go in a chassis on the workbench, then the server gets an operating
 * system and something to host, then it's racked, powered and cabled. What it earns comes from its parts:
 * each kind of hosting serves as many customers as its scarcest part allows, and pays per customer,
 * plus 25% for each of its bonuses the parts meet.
 */
final class Servers
{
    /** Where parts go in a build, in the order they go in. */
    public const KINDS = ['board', 'cpu', 'ram', 'drive', 'm2', 'gpu'];
    public const MAX_NAME = 20;
    public const BONUS = 25; // percent, per bonus met

    /** Operating systems: cost is the licence, per server; pct is what it adds to income. */
    public const SYSTEMS = [
        'anvil'   => ['name' => 'Anvil Linux', 'cost' => 0, 'pct' => 0, 'level' => 1, 'text' => 'Free and open source. Runs everything.'],
        'bastion' => ['name' => 'Bastion Server', 'cost' => 25000, 'pct' => 10, 'level' => 3, 'text' => 'A paid licence with support: customers pay 10% more for it.'],
    ];

    /**
     * What a server can host. pay: credits per second per customer. needs: how much of each part one
     * customer uses (load is CPU load, ai is GPU power). The scarcest one sets how many fit.
     */
    public const APPS = [
        'web'     => ['name' => 'Web hosting', 'text' => 'Cheap and steady. Runs on almost anything.', 'pay' => 4.4, 'needs' => ['load' => 1, 'gb' => 0.25], 'bonus' => ['fast']],
        'db'      => ['name' => 'Database', 'text' => 'Pays well. Wants fast drives and lots of RAM.', 'pay' => 16, 'needs' => ['load' => 4, 'gb' => 2], 'bonus' => ['fast', 'ram']],
        'storage' => ['name' => 'Cloud storage', 'text' => 'Easy on the CPU. Fill the bays with big drives.', 'pay' => 6, 'needs' => ['tb' => 1, 'load' => 0.25], 'bonus' => ['tb4', 'tb24']],
        'game'    => ['name' => 'Game servers', 'text' => 'Wants many cores in little space, and RAM to match.', 'pay' => 17, 'needs' => ['load' => 4, 'gb' => 1], 'bonus' => ['cores', 'ram']],
        'ai'      => ['name' => 'AI hosting', 'text' => 'Needs a GPU. Pays the most per customer.', 'pay' => 40, 'needs' => ['ai' => 1, 'load' => 0.5], 'bonus' => ['nvme', 'gpuram']],
    ];
    private const PART_WORD = ['load' => 'CPU', 'gb' => 'RAM', 'tb' => 'storage', 'ai' => 'GPU power'];

    /* ---------- the catalogue ---------- */

    /** Every server part: code => {name, kind, spec}. */
    public static function catalogue(): array
    {
        static $all = null;
        if ($all === null) {
            $all = [];
            foreach (Db::all('SELECT code, name, part_kind, spec FROM item_types WHERE part_kind IS NOT NULL') as $r) {
                $all[$r['code']] = ['name' => $r['name'], 'kind' => $r['part_kind'], 'spec' => json_decode((string) $r['spec'], true) ?: []];
            }
        }
        return $all;
    }

    private static function part(?string $code): ?array
    {
        return $code === null ? null : (self::catalogue()[$code] ?? null);
    }

    private static function spec(?string $code): array
    {
        return self::part($code)['spec'] ?? [];
    }

    public static function isChassis(string $code): bool
    {
        return (self::part($code)['kind'] ?? null) === 'chassis';
    }

    /* ---------- reading a build ---------- */

    /** @return array{id:int,name:string,chassis:string,parts:array,os:?string,boot:?string,app:?string,on_bench:bool,device_id:?int} */
    private static function hydrate(array $r): array
    {
        $p = json_decode((string) $r['parts'], true) ?: [];
        return ['id' => (int) $r['id'], 'name' => $r['name'], 'chassis' => $r['chassis'],
            'parts' => ['board' => $p['board'] ?? null, 'cpu' => $p['cpu'] ?? null, 'ram' => $p['ram'] ?? [], 'drive' => $p['drive'] ?? [], 'm2' => $p['m2'] ?? [], 'gpu' => $p['gpu'] ?? []],
            'os' => $r['os'], 'boot' => $r['boot'], 'app' => $r['app'], 'on_bench' => (bool) $r['on_bench'],
            'device_id' => $r['device_id'] === null ? null : (int) $r['device_id']];
    }

    /** The student's servers, oldest first. */
    public static function builds(int $userId): array
    {
        return Db::gearMemo("builds:$userId", fn () => array_map(self::hydrate(...), Db::all('SELECT * FROM server_builds WHERE user_id = ? ORDER BY id', [$userId])));
    }

    /** One of the student's servers, locked for a change. Call inside a transaction. */
    private static function lock(int $userId, int $buildId): array
    {
        $r = Db::one('SELECT * FROM server_builds WHERE id = ? AND user_id = ? FOR UPDATE', [$buildId, $userId]);
        if ($r === null) {
            throw new GameError('That server isn’t there any more.');
        }
        return self::hydrate($r);
    }

    /** How many slots of each kind the chassis and its board give. */
    public static function slots(array $b): array
    {
        $c = self::spec($b['chassis']);
        $m = self::spec($b['parts']['board']);
        return ['ram' => (int) ($m['ram'] ?? 0), 'drive' => (int) ($c['bays'] ?? 0), 'm2' => (int) ($m['m2'] ?? 0),
            'gpu' => min((int) ($c['gpu'] ?? 0), (int) ($m['gpu'] ?? 0))];
    }

    /** What the fitted parts add up to. */
    public static function stats(array $b): array
    {
        $c = self::spec($b['chassis']);
        $cpu = self::spec($b['parts']['cpu']);
        $s = ['u' => (int) ($c['u'] ?? 1), 'cores' => (int) ($cpu['cores'] ?? 0), 'load' => (int) ($cpu['load'] ?? 0), 'gb' => 0, 'tb' => 0, 'ai' => 0,
            'drives' => 0, 'fast' => 0, 'nvme' => 0, 'gpus' => 0,
            'watts' => (int) ($c['w'] ?? 0) + (int) ($cpu['w'] ?? 0) + (int) (self::spec($b['parts']['board'])['w'] ?? 0)];
        foreach (array_filter($b['parts']['ram']) as $code) {
            $p = self::spec($code);
            $s['gb'] += (int) ($p['gb'] ?? 0);
            $s['watts'] += (int) ($p['w'] ?? 0);
        }
        foreach (array_filter([...$b['parts']['drive'], ...$b['parts']['m2']]) as $code) {
            $p = self::spec($code);
            $s['drives']++;
            $s['tb'] += (int) ($p['tb'] ?? 0);
            $s['fast'] += ($p['type'] ?? 'hdd') === 'hdd' ? 0 : 1;
            $s['nvme'] += ($p['type'] ?? '') === 'nvme' ? 1 : 0;
            $s['watts'] += (int) ($p['w'] ?? 0);
        }
        foreach (array_filter($b['parts']['gpu']) as $code) {
            $p = self::spec($code);
            $s['gpus']++;
            $s['ai'] += (int) ($p['ai'] ?? 0);
            $s['watts'] += (int) ($p['w'] ?? 0);
        }
        return $s;
    }

    /** What it still needs before it can start up, in plain words. Empty: the hardware is complete. */
    public static function missing(array $b): array
    {
        $s = self::stats($b);
        return array_values(array_filter([
            $b['parts']['board'] ? null : 'a motherboard',
            $b['parts']['cpu'] ? null : 'a CPU',
            $s['gb'] > 0 ? null : 'memory',
            $s['drives'] > 0 ? null : 'storage',
        ]));
    }

    /** Each bonus: [met, what it asks for and what there is]. */
    private static function bonus(string $code, array $s): array
    {
        $perU = fn (int $n) => intdiv($n, max(1, $s['u']));
        $ramPerCore = $s['cores'] ? $s['gb'] / $s['cores'] : 0;
        $ramPerGpu = $s['gpus'] ? $s['gb'] / $s['gpus'] : 0;
        return match ($code) {
            'fast'   => [$s['drives'] > 0 && $s['fast'] === $s['drives'], sprintf('every drive an SSD or NVMe: %d of %d', $s['fast'], $s['drives'])],
            'ram'    => [$ramPerCore >= 4, sprintf('4 GB of RAM per core: has %s', self::num($ramPerCore))],
            'cores'  => [$perU($s['cores']) >= 8, sprintf('8 cores per U: has %d', $perU($s['cores']))],
            'tb4'    => [$perU($s['tb']) >= 4, sprintf('4 TB per U: has %d', $perU($s['tb']))],
            'tb24'   => [$perU($s['tb']) >= 24, sprintf('24 TB per U: has %d', $perU($s['tb']))],
            'nvme'   => [$s['nvme'] > 0, $s['nvme'] > 0 ? 'an NVMe drive for the models' : 'an NVMe drive for the models: has none'],
            'gpuram' => [$s['gpus'] > 0 && $ramPerGpu >= 32, sprintf('32 GB of RAM per GPU: has %s', self::num($ramPerGpu))],
        };
    }

    private static function num(float $n): string
    {
        return rtrim(rtrim(number_format($n, 1), '0'), '.');
    }

    /**
     * What this server could host with the parts in it.
     * @return list<array{code:string,name:string,text:string,customers:int,rate:int,more:string,bonuses:list<array{met:bool,text:string}>}>
     */
    public static function offers(array $b): array
    {
        $s = self::stats($b);
        $osPct = self::SYSTEMS[$b['os'] ?? '']['pct'] ?? 0;
        $out = [];
        foreach (self::APPS as $code => $a) {
            $fits = INF;
            $tight = 'load';
            foreach ($a['needs'] as $what => $each) {
                if ($s[$what] / $each < $fits) {
                    $fits = $s[$what] / $each;
                    $tight = $what;
                }
            }
            $customers = (int) floor($fits);
            $bonuses = [];
            $mult = 1.0;
            foreach ($a['bonus'] as $bonus) {
                [$met, $text] = self::bonus($bonus, $s);
                $mult += $met ? self::BONUS / 100 : 0;
                $bonuses[] = ['met' => $met, 'text' => $text];
            }
            $out[] = ['code' => $code, 'name' => $a['name'], 'text' => $a['text'], 'customers' => $customers,
                'rate' => (int) round($customers * $a['pay'] * $mult * (1 + $osPct / 100)),
                'more' => self::PART_WORD[$tight], 'bonuses' => $bonuses];
        }
        return $out;
    }

    /** Credits per second it makes once online (before network boosts): 0 until it's whole, with a system and something to host. */
    public static function rate(array $b): int
    {
        if ($b['os'] === null || $b['app'] === null || self::missing($b)) {
            return 0;
        }
        foreach (self::offers($b) as $o) {
            if ($o['code'] === $b['app']) {
                return $o['rate'];
            }
        }
        return 0;
    }

    /**
     * The racked servers, by device: what each earns online, its watts, and whether its power cable
     * runs to a PDU. Income, power and the map all read this.
     * @return array<int, array{rate:int, watts:int, plugged:bool, build:int}>
     */
    public static function racked(int $userId): array
    {
        return Db::gearMemo("racked:$userId", function () use ($userId): array {
            $out = [];
            foreach (self::builds($userId) as $b) {
                if ($b['device_id'] !== null) {
                    $out[$b['device_id']] = ['rate' => self::rate($b), 'watts' => self::stats($b)['watts'], 'plugged' => false, 'build' => $b['id']];
                }
            }
            if ($out) {
                foreach (Db::all('SELECT c.a_device_id a, c.b_device_id b, da.item_code ai, db.item_code bi FROM cables c
                                    JOIN devices da ON da.id = c.a_device_id JOIN devices db ON db.id = c.b_device_id
                                   WHERE c.user_id = ? AND c.cable_code = "power" AND c.status = "up"', [$userId]) as $c) {
                    foreach ([[$c['a'], $c['bi']], [$c['b'], $c['ai']]] as [$server, $other]) {
                        if ($other === Racks::PDU && isset($out[(int) $server])) {
                            $out[(int) $server]['plugged'] = true;
                        }
                    }
                }
            }
            return $out;
        });
    }

    /* ---------- at the workbench ---------- */

    /** Takes one of an item out of the inventory. Call inside a transaction. */
    private static function takeItem(int $userId, string $code, string $name): void
    {
        $inv = Db::one('SELECT quantity FROM inventory WHERE user_id = ? AND item_code = ? FOR UPDATE', [$userId, $code]);
        if ((int) ($inv['quantity'] ?? 0) < 1) {
            throw new GameError(sprintf('You have no %s. The shop sells them under Server parts.', $name));
        }
        Db::exec('UPDATE inventory SET quantity = quantity - 1 WHERE user_id = ? AND item_code = ?', [$userId, $code]);
    }

    private static function save(array $b): void
    {
        Db::exec('UPDATE server_builds SET parts = ?, os = ?, boot = ?, app = ? WHERE id = ?', [json_encode($b['parts']), $b['os'], $b['boot'], $b['app'], $b['id']]);
    }

    /** Puts an empty chassis on the workbench: a new server. Whatever was there goes on the shelf. Returns its id. */
    public static function start(int $userId, string $chassis): int
    {
        if (!self::isChassis($chassis)) {
            throw new GameError('Start with a chassis.');
        }
        return Db::transaction(function () use ($userId, $chassis): int {
            Db::one('SELECT id FROM users WHERE id = ? FOR UPDATE', [$userId]); // one change at a time, so names stay unique
            self::takeItem($userId, $chassis, self::part($chassis)['name']);
            Db::exec('UPDATE server_builds SET on_bench = 0 WHERE user_id = ?', [$userId]);
            $n = 0;
            foreach ([...array_column(Db::all('SELECT name FROM server_builds WHERE user_id = ?', [$userId]), 'name'),
                ...array_column(Db::all('SELECT label FROM devices WHERE user_id = ?', [$userId]), 'label')] as $name) {
                $n = preg_match('/^Server-(\d{1,6})$/', $name, $m) ? max($n, (int) $m[1]) : $n;
            }
            Db::exec('INSERT INTO server_builds (user_id, name, chassis, parts, on_bench) VALUES (?, ?, ?, ?, 1)',
                [$userId, 'Server-' . ($n + 1), $chassis, json_encode(['board' => null, 'cpu' => null, 'ram' => [], 'drive' => [], 'm2' => [], 'gpu' => []])]);
            return (int) Db::pdo()->lastInsertId();
        });
    }

    private static function mustBeOnBench(array $b): void
    {
        if ($b['device_id'] !== null) {
            throw new GameError(sprintf('%s is in a rack. Take it out first, then open it up on the workbench.', $b['name']));
        }
        if (!$b['on_bench']) {
            throw new GameError(sprintf('Put %s on the workbench first.', $b['name']));
        }
    }

    /** Fits a part from the inventory in the slot given, or the first one free. Returns what happened. */
    public static function fit(int $userId, int $buildId, string $code, ?int $slot = null): string
    {
        $p = self::part($code);
        if ($p === null || $p['kind'] === 'chassis') {
            throw new GameError('That isn’t a server part.');
        }
        return Db::transaction(function () use ($userId, $buildId, $code, $slot, $p): string {
            $b = self::lock($userId, $buildId);
            self::mustBeOnBench($b);
            $kind = $p['kind'] === 'drive' && ($p['spec']['type'] ?? '') === 'nvme' ? 'm2' : $p['kind'];
            if ($why = self::fitProblem($b, $code)) {
                throw new GameError($why);
            }
            if ($kind === 'board' || $kind === 'cpu') {
                $b['parts'][$kind] = $code;
            } else {
                $n = self::slots($b)[$kind];
                $list = array_replace(array_fill(0, $n, null), $b['parts'][$kind]);
                if ($slot !== null && ($slot < 0 || $slot >= $n || $list[$slot] !== null)) {
                    throw new GameError('That slot is taken. Pick a free one.');
                }
                $list[$slot ?? (int) array_search(null, $list, true)] = $code;
                $b['parts'][$kind] = array_values($list);
            }
            self::takeItem($userId, $code, $p['name']);
            self::save($b);
            return sprintf('Fitted the %s in %s.', $p['name'], $b['name']);
        });
    }

    /** Why a part can't go in this server now, or null if it can. Mirrored by fitProblem() in workshop.js. */
    public static function fitProblem(array $b, string $code): ?string
    {
        $p = self::part($code);
        $s = $p['spec'];
        $board = self::spec($b['parts']['board']);
        $u = (int) self::spec($b['chassis'])['u'];
        $slots = self::slots($b);
        $full = fn (string $kind) => count(array_filter($b['parts'][$kind])) >= $slots[$kind];
        $tooBig = (int) ($s['u'] ?? 1) > $u ? sprintf('The %s is too big for a %dU chassis. It needs %dU or more.', $p['name'], $u, $s['u']) : null;
        if (in_array($p['kind'], ['cpu', 'ram', 'gpu'], true) && !$board) {
            return 'Fit the motherboard first: that’s what it plugs into.';
        }
        switch ($p['kind']) {
            case 'board':
                return $board ? 'There’s already a motherboard in it. Take that out first.' : $tooBig;
            case 'cpu':
                return $b['parts']['cpu'] ? 'There’s already a CPU in it. Take that out first.'
                    : ($s['socket'] !== $board['socket'] ? sprintf('Wrong socket: the %s is %s, and this board takes %s CPUs.', $p['name'], $s['socket'], $board['socket']) : null);
            case 'ram':
                return $s['ddr'] !== $board['ddr'] ? sprintf('This board takes %s, not %s.', $board['ddr'], $s['ddr']) : ($full('ram') ? 'Every RAM slot is full.' : null);
            case 'drive':
                if ($s['type'] !== 'nvme') {
                    return $full('drive') ? 'Every drive bay is full.' : null;
                }
                return !$board ? 'Fit the motherboard first: NVMe drives plug into its M.2 slot.' : ($full('m2') ? 'Every M.2 slot is full.' : null);
            case 'gpu':
                return $tooBig ?? ($full('gpu') ? 'Every GPU slot is full.' : null);
        }
        return 'That isn’t a server part.';
    }

    /** Takes a part out, back to the inventory. */
    public static function take(int $userId, int $buildId, string $kind, int $slot = 0): string
    {
        return Db::transaction(function () use ($userId, $buildId, $kind, $slot): string {
            $b = self::lock($userId, $buildId);
            self::mustBeOnBench($b);
            $single = $kind === 'board' || $kind === 'cpu';
            $code = in_array($kind, self::KINDS, true) ? ($single ? $b['parts'][$kind] : ($b['parts'][$kind][$slot] ?? null)) : null;
            if ($code === null) {
                throw new GameError('There’s nothing in that slot.');
            }
            if ($kind === 'board' && ($b['parts']['cpu'] || array_filter([...$b['parts']['ram'], ...$b['parts']['m2'], ...$b['parts']['gpu']]))) {
                throw new GameError('Take everything off the motherboard first: CPU, RAM, NVMe and GPUs.');
            }
            $note = '';
            if ($single) {
                $b['parts'][$kind] = null;
            } else {
                $b['parts'][$kind][$slot] = null;
                if ($b['boot'] === "$kind:$slot") { // the drive with the operating system on it
                    $note = ' Its operating system was on that drive.';
                    $b['os'] = $b['boot'] = $b['app'] = null;
                }
            }
            self::save($b);
            Rules::giveItem($userId, $code);
            return sprintf('Took the %s out of %s.%s', self::part($code)['name'], $b['name'], $note);
        });
    }

    /** Puts a server on the workbench (the one there goes on the shelf), or just clears the bench with $on false. */
    public static function bench(int $userId, int $buildId, bool $on): void
    {
        Db::transaction(function () use ($userId, $buildId, $on): void {
            $b = self::lock($userId, $buildId);
            if ($on && $b['device_id'] !== null) {
                throw new GameError(sprintf('%s is in a rack. Take it out of there first.', $b['name']));
            }
            Db::exec('UPDATE server_builds SET on_bench = 0 WHERE user_id = ?', [$userId]);
            if ($on) {
                Db::exec('UPDATE server_builds SET on_bench = 1 WHERE id = ?', [$buildId]);
            }
        });
    }

    /** Takes a server apart: the chassis and every part go back to the inventory. */
    public static function scrap(int $userId, int $buildId): string
    {
        return Db::transaction(function () use ($userId, $buildId): string {
            $b = self::lock($userId, $buildId);
            self::mustBeOnBench($b);
            $p = $b['parts'];
            foreach (array_filter([$b['chassis'], $p['board'], $p['cpu'], ...$p['ram'], ...$p['drive'], ...$p['m2'], ...$p['gpu']]) as $code) {
                Rules::giveItem($userId, $code);
            }
            Db::exec('DELETE FROM server_builds WHERE id = ?', [$buildId]);
            return sprintf('Took %s apart. Its parts are back in your inventory.', $b['name']);
        });
    }

    public static function rename(int $userId, int $buildId, string $name): void
    {
        $name = trim(preg_replace('/\s+/u', ' ', $name) ?? '');
        if ($name === '' || mb_strlen($name) > self::MAX_NAME || preg_match('/[\p{C}<>]/u', $name)) {
            throw new GameError(sprintf('Give it a name of 1 to %d characters.', self::MAX_NAME));
        }
        Db::transaction(function () use ($userId, $buildId, $name): void {
            $b = self::lock($userId, $buildId);
            if (Db::one('SELECT 1 FROM server_builds WHERE user_id = ? AND name = ? AND id <> ?', [$userId, $name, $buildId])
                || Db::one('SELECT 1 FROM devices WHERE user_id = ? AND label = ? AND id <> ?', [$userId, $name, $b['device_id'] ?? 0])) {
                throw new GameError('Something else you own already has that name.');
            }
            Db::exec('UPDATE server_builds SET name = ? WHERE id = ?', [$name, $buildId]);
            if ($b['device_id'] !== null) {
                Db::exec('UPDATE devices SET label = ? WHERE id = ?', [$name, $b['device_id']]);
            }
        });
    }

    /* ---------- software ---------- */

    /** Installs an operating system on the first drive. Installing over an old one wipes what it hosted. */
    public static function installOs(int $userId, int $buildId, string $os): string
    {
        $sys = self::SYSTEMS[$os] ?? throw new GameError('Pick an operating system.');
        return Db::transaction(function () use ($userId, $buildId, $os, $sys): string {
            $me = Db::one('SELECT credits, level FROM users WHERE id = ? FOR UPDATE', [$userId]);
            $b = self::lock($userId, $buildId);
            if ($need = self::missing($b)) {
                throw new GameError(sprintf('%s won’t start yet. It still needs %s.', $b['name'], implode(', ', $need)));
            }
            if ($b['os'] === $os) {
                throw new GameError(sprintf('%s already runs %s.', $b['name'], $sys['name']));
            }
            if ((int) $me['level'] < $sys['level']) {
                throw new GameError(sprintf('Reach level %d to use %s.', $sys['level'], $sys['name']));
            }
            if ((int) $me['credits'] < $sys['cost']) {
                throw new GameError(sprintf('A %s licence costs %s credits. You need %s more.', $sys['name'], Money::short($sys['cost']), Money::short($sys['cost'] - (int) $me['credits'])));
            }
            Db::exec('UPDATE users SET credits = credits - ? WHERE id = ?', [$sys['cost'], $userId]);
            foreach (['m2', 'drive'] as $kind) { // the first drive there is becomes the boot drive (a bay before an M.2 slot)
                foreach (array_reverse($b['parts'][$kind], true) as $i => $code) {
                    $b['boot'] = $code !== null ? "$kind:$i" : $b['boot'];
                }
            }
            $b['os'] = $os;
            $b['app'] = null;
            self::save($b);
            $msg = sprintf('%s is installed on %s.', $sys['name'], $b['name']);
            Rules::log($userId, 'ok', $msg);
            return $msg;
        });
    }

    /** Picks what a server hosts. Free to change at any time. */
    public static function host(int $userId, int $buildId, string $app): string
    {
        return Db::transaction(function () use ($userId, $buildId, $app): string {
            $b = self::lock($userId, $buildId);
            if ($b['os'] === null) {
                throw new GameError(sprintf('Install an operating system on %s first.', $b['name']));
            }
            $offer = array_column(self::offers($b), null, 'code')[$app] ?? throw new GameError('Pick something to host.');
            if ($offer['customers'] < 1) {
                throw new GameError(sprintf('%s can’t host that: it needs more %s.', $b['name'], $offer['more']));
            }
            $b['app'] = $app;
            self::save($b);
            $msg = sprintf('%s now hosts for up to %d customer%s: %s.', $b['name'], $offer['customers'], $offer['customers'] === 1 ? '' : 's', $offer['name']);
            Rules::log($userId, 'ok', $msg);
            return $msg;
        });
    }

    /* ---------- racking ---------- */

    /** Mounts a finished server in the rack at (x, y), at U `u` (or the lowest free one). Returns its name. */
    public static function rack(int $userId, int $buildId, int $x, int $y, ?int $u = null): string
    {
        return Db::transaction(function () use ($userId, $buildId, $x, $y, $u): string {
            $b = self::lock($userId, $buildId);
            if ($b['device_id'] !== null) {
                throw new GameError(sprintf('%s is already in a rack.', $b['name']));
            }
            if ($need = self::missing($b)) {
                throw new GameError(sprintf('%s isn’t finished. It still needs %s.', $b['name'], implode(', ', $need)));
            }
            $location = Db::one('SELECT location FROM users WHERE id = ?', [$userId])['location'];
            $size = (int) self::spec($b['chassis'])['u'];
            $u = Racks::spotFor($userId, $location, $x, $y, $size, $b['name'], $u);
            Db::exec('INSERT INTO devices (user_id, item_code, label, location, tile_x, tile_y, rack_u) VALUES (?, ?, ?, ?, ?, ?, ?)',
                [$userId, $b['chassis'], $b['name'], $location, $x, $y, $u]);
            Db::exec('UPDATE server_builds SET device_id = ?, on_bench = 0 WHERE id = ?', [(int) Db::pdo()->lastInsertId(), $buildId]);
            Rules::log($userId, 'ok', sprintf('Mounted %s in the rack at U%d%s.', $b['name'], $u, $size > 1 ? '-' . ($u + $size - 1) : ''));
            return $b['name'];
        });
    }

    /** Is this device a hand-built server? Taking one off the map leaves it whole, on the parts shelf. */
    public static function isBuilt(int $deviceId): bool
    {
        return Db::one('SELECT 1 FROM server_builds WHERE device_id = ?', [$deviceId]) !== null;
    }

    /* ---------- for the client and the objectives ---------- */

    /** Everything the workshop screen shows. $earning: device id => credits per second now. */
    public static function forClient(int $userId, array $earning): array
    {
        $online = array_fill_keys(array_map(fn ($d) => (int) $d['id'], Income::online($userId)), true);
        $racked = self::racked($userId);
        $where = array_column(Db::all('SELECT d.id, d.location FROM devices d JOIN server_builds b ON b.device_id = d.id WHERE d.user_id = ?', [$userId]), 'location', 'id');
        $builds = array_map(function (array $b) use ($online, $racked, $where, $earning): array {
            $id = $b['device_id'];
            foreach (self::slots($b) as $kind => $n) { // one entry per slot, null when it's empty
                $b['parts'][$kind] = $n ? array_values(array_replace(array_fill(0, $n, null), $b['parts'][$kind])) : [];
            }
            return ['id' => $b['id'], 'name' => $b['name'], 'chassis' => $b['chassis'], 'parts' => $b['parts'], 'os' => $b['os'], 'boot' => $b['boot'], 'app' => $b['app'],
                'onBench' => $b['on_bench'], 'deviceId' => $id, 'place' => $id === null ? null : Layout::location($where[$id])['name'],
                'stats' => self::stats($b), 'missing' => self::missing($b), 'offers' => self::offers($b), 'rate' => self::rate($b),
                'power' => $id !== null && $racked[$id]['plugged'], 'network' => $id !== null && isset($online[$id]), 'earning' => $id === null ? 0 : ($earning[$id] ?? 0)];
        }, self::builds($userId));
        $systems = [];
        foreach (self::SYSTEMS as $code => $s) {
            $systems[] = ['code' => $code] + $s;
        }
        return ['builds' => $builds, 'parts' => self::catalogue(), 'systems' => $systems];
    }

    /** Has the student got this far with any server? Objectives use it: parts, built, os, app, online. */
    public static function reached(int $userId, string $step): bool
    {
        $builds = self::builds($userId);
        if ($step === 'parts') {
            return $builds || Db::one('SELECT 1 FROM inventory i JOIN item_types t ON t.code = i.item_code WHERE i.user_id = ? AND i.quantity > 0 AND t.part_kind = "chassis"', [$userId]) !== null;
        }
        $online = $step === 'online' ? Income::summary($userId)['byDevice'] : [];
        foreach ($builds as $b) {
            if (match ($step) {
                'built'  => !self::missing($b),
                'os'     => $b['os'] !== null,
                'app'    => $b['app'] !== null,
                'online' => $b['device_id'] !== null && isset($online[$b['device_id']]),
                default  => false,
            }) {
                return true;
            }
        }
        return false;
    }
}
