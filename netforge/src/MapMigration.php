<?php
declare(strict_types=1);

namespace NetForge;

/**
 * Moves a student's gear onto the redesigned office and datacentre (phase 4: rooms and interior walls),
 * off the tiles where the garage's server rack stands now (version 5),
 * off the new workbenches and computer desks (version 6),
 * and onto the stripped-back maps where only servers in racks earn (version 7): see migrate7().
 * Runs once per student, the first time their game loads after the change:
 *  - the datacentre's two desk spots moved from the bottom of the data hall into the operations centre,
 *    and whatever stood on them moves with them;
 *  - gear or bought furniture now standing where a new wall or built-in furniture is goes back to the
 *    inventory (with its cables, modules and GPU card), and the student is told;
 *  - a student standing inside a new wall is moved to the entrance.
 */
final class MapMigration
{
    public const VERSION = 8; // users.map_version once this student's gear is on the current plans
    /** Old desk spot => new desk spot, in the datacentre. */
    public const DESK_MOVES = [[4, 16, 25, 10], [11, 16, 31, 10]];

    /** $version: the student's users.map_version, when the caller already has it. */
    public static function run(int $userId, ?int $version = null): void
    {
        $version ??= (int) (Db::one('SELECT map_version FROM users WHERE id = ?', [$userId])['map_version'] ?? self::VERSION);
        if ($version >= self::VERSION) {
            return;
        }
        Racks::adopt($userId); // rack gear from before racks had U-slots: mount it, with a PDU
        if ($version < 7) {
            Db::transaction(fn () => self::migrate7($userId));
        }
        if ($version < 8) {
            Db::transaction(fn () => self::migrate8($userId));
        }
        Db::transaction(function () use ($userId, $version): void {
            foreach ($version < 4 ? self::DESK_MOVES : [] as [$ox, $oy, $nx, $ny]) {
                Db::exec('UPDATE devices SET tile_x = ?, tile_y = ? WHERE user_id = ? AND location = "datacentre" AND tile_x = ? AND tile_y = ? AND rack_u IS NULL',
                    [$nx, $ny, $userId, $ox, $oy]);
            }
            $returned = [];
            foreach ($version !== 4 ? ['garage', 'office', 'datacentre'] : ['garage'] as $loc) { // v6: a workbench and a computer desk in every place
                $solid = self::solid($loc);
                if ($loc === 'garage' && $version === 4) { // small gear stood on this bit of floor before the rack did
                    foreach (Layout::slotsFor($loc, ['rack']) as $s) {
                        $solid["{$s['x']},{$s['y']}"] = $solid["{$s['x']}," . ($s['y'] + 1)] = true;
                    }
                }
                $anchors = [];
                foreach (Layout::location($loc)['slots'] as $s) {
                    if ($loc !== 'garage' || $s['kind'] !== 'rack') {
                        $anchors[$s['x'] . ',' . $s['y']] = true;
                    }
                }
                // bought furniture in the way of walls, built-in furniture or built-in spots (and anything mounted in a bought rack there)
                $blocked = Layout::staticBlocked($loc);
                foreach (Db::all('SELECT f.id, f.item_code, f.tile_x, f.tile_y, t.name, t.furniture_type FROM user_furniture f JOIN item_types t ON t.code = f.item_code
                                   WHERE f.user_id = ? AND f.location = ?', [$userId, $loc]) as $f) {
                    if (!self::hits($blocked, Layout::furnitureTiles($f['furniture_type'], (int) $f['tile_x'], (int) $f['tile_y'], false))) {
                        continue;
                    }
                    foreach (Db::all('SELECT id FROM devices WHERE user_id = ? AND location = ? AND tile_x = ? AND tile_y = ? AND rack_u IS NOT NULL',
                                     [$userId, $loc, $f['tile_x'], $f['tile_y']]) as $d) {
                        $returned[] = self::evictDevice($userId, (int) $d['id']);
                    }
                    Db::exec('DELETE FROM user_furniture WHERE id = ?', [$f['id']]);
                    Rules::giveItem($userId, $f['item_code']);
                    $returned[] = $f['name'];
                }
                // devices standing on a new wall or piece of furniture (gear on a built-in spot stays)
                foreach (Db::all('SELECT d.id, d.tile_x, d.tile_y, t.height FROM devices d JOIN item_types t ON t.code = d.item_code
                                   WHERE d.user_id = ? AND d.location = ? AND d.rack_u IS NULL AND d.fixed = 0', [$userId, $loc]) as $d) {
                    if (isset($anchors[$d['tile_x'] . ',' . $d['tile_y']])) {
                        continue;
                    }
                    if (self::hits($solid, array_map(fn ($j) => [(int) $d['tile_x'], (int) $d['tile_y'] + $j], range(0, max(1, (int) $d['height']) - 1)))) {
                        $returned[] = self::evictDevice($userId, (int) $d['id']);
                    }
                }
            }
            // a student standing inside a new wall starts at the entrance
            $u = Db::one('SELECT location, pos_x, pos_y FROM users WHERE id = ?', [$userId]);
            if (isset(Layout::staticBlocked($u['location'])[$u['pos_x'] . ',' . $u['pos_y']])) {
                $spawn = Layout::location($u['location'])['spawn'];
                Db::exec('UPDATE users SET pos_x = ?, pos_y = ? WHERE id = ?', [$spawn['x'], $spawn['y'], $userId]);
            }
            if ($returned) {
                Rules::log($userId, 'info', sprintf('%s. %s %s in the way, so %s back in your inventory to place again.',
                    match (true) {
                        $version < 4 => 'The office and datacentre have new rooms',
                        $version === 4 => 'There’s a server rack in the garage now',
                        $version === 5 => 'Every place has a workbench and a computer desk now',
                        default => 'Every place is now a workshop and a server floor',
                    }, implode(', ', array_unique($returned)), count($returned) === 1 ? 'was' : 'were', count($returned) === 1 ? 'it’s' : 'they’re'));
            }
            Db::exec('UPDATE users SET map_version = ? WHERE id = ?', [self::VERSION, $userId]);
        });
    }

    /** What laptops, desktops and office desks cost: what a player gets back for each (they aren't sold any more). */
    public const REFUNDS = ['laptop' => 3000, 'pc' => 250000, 'work_laptop' => 15000, 'desk_kit' => 80000, 'wmp300n' => 2000,
        // the gear that earned standing on the floor: only rack gear earns now
        'smartphone' => 2500, 'printer' => 5000, 'tablet' => 9000, 'smart_tv' => 25000, 'ip_phone' => 90000,
        'iot_light' => 1500, 'iot_plug' => 4000, 'iot_thermo' => 20000, 'iot_waste' => 250000, 'iot_env' => 300000,
        'iot_parking' => 350000, 'iot_street' => 3000000, 'iot_traffic' => 5000000, 'iot_plc' => 60000000,
        'wpc300n' => 1000];
    /** The garage's old shelf spots => its new ones (the computer desk stands where the shelf was). */
    public const SHELF_MOVES = [[6, 2, 10, 2], [7, 2, 11, 2]];
    /** Where the garage's built-in rack stood, before it moved to the back as the player's own. */
    public const OLD_GARAGE_RACK = [9, 2];

    /**
     * Gear that isn't in the game any more, refunded at its old shop price: placed ones go back to the
     * inventory first (with their cables), then everything is paid for and taken away. Returns the credits.
     */
    public static function refundLegacy(int $userId): int
    {
        $refund = 0;
        $codes = array_keys(self::REFUNDS);
        $in = implode(',', array_fill(0, count($codes), '?'));
        foreach (Db::all("SELECT id, item_code FROM devices WHERE user_id = ? AND item_code IN ($in)", [$userId, ...$codes]) as $d) {
            self::evictDevice($userId, (int) $d['id']);
        }
        $desks = (int) Db::one('SELECT COUNT(*) n FROM user_furniture WHERE user_id = ? AND item_code = "desk_kit"', [$userId])['n'];
        if ($desks > 0) {
            Db::exec('DELETE FROM user_furniture WHERE user_id = ? AND item_code = "desk_kit"', [$userId]);
            Rules::giveItem($userId, 'desk_kit', $desks);
        }
        foreach (Db::all("SELECT item_code, quantity FROM inventory WHERE user_id = ? AND item_code IN ($in)", [$userId, ...$codes]) as $i) {
            $refund += self::REFUNDS[$i['item_code']] * (int) $i['quantity'];
            Db::exec('DELETE FROM inventory WHERE user_id = ? AND item_code = ?', [$userId, $i['item_code']]);
        }
        Db::exec("DELETE FROM user_wishlist WHERE user_id = ? AND item_code IN ($in)", [$userId, ...$codes]);
        if ($refund > 0) {
            Db::exec('UPDATE users SET credits = credits + ? WHERE id = ?', [$refund, $userId]);
        }
        return $refund;
    }

    /**
     * Version 7: every place is a small workshop (workbench and computer) and a big server floor,
     * and money only comes from gear mounted in racks.
     *  - laptops, desktops, office desks and the phones and IoT gear that earned on the floor (placed or in
     *    the inventory) are refunded;
     *  - the garage's rack moves to the back of the garage as the player's own, gear and all;
     *  - the office and datacentre racks are gone: what was mounted in them goes back to the inventory
     *    (a hand-built server stays whole, on the parts shelf); the player's own racks stay;
     *  - desk workers leave (the role is gone), and their resumes go;
     *  - each place gets its desk computer, where console cables plug in, and the garage its own rack.
     */
    private static function migrate7(int $userId): void
    {
        $refund = self::refundLegacy($userId);
        // the garage's rack moved to the back of the garage, as the player's own: its gear moves with it
        $at = Layout::location('garage')['starterRack'];
        $near = [$userId, $at['x'], $at['y'] - 1, $at['y'] + 1];
        if (!Db::one('SELECT 1 FROM user_furniture WHERE user_id = ? AND location = "garage" AND tile_x = ? AND tile_y = ?', [$userId, $at['x'], $at['y']])) {
            if (!Db::one('SELECT 1 FROM devices WHERE user_id = ? AND location = "garage" AND tile_x = ? AND tile_y BETWEEN ? AND ? AND rack_u IS NULL', $near)
                && !Db::one('SELECT 1 FROM user_furniture WHERE user_id = ? AND location = "garage" AND tile_x = ? AND tile_y BETWEEN ? AND ?', $near)) {
                Starter::placeRack($userId);
                Db::exec('UPDATE devices SET tile_x = ?, tile_y = ? WHERE user_id = ? AND location = "garage" AND tile_x = ? AND tile_y = ? AND rack_u IS NOT NULL',
                    [$at['x'], $at['y'], $userId, ...self::OLD_GARAGE_RACK]);
            } else {
                Rules::giveItem($userId, 'server_rack');
            }
        }
        // the other built-in racks: gear mounted anywhere but in a rack the player owns goes back to the inventory
        $own = [];
        foreach (Db::all('SELECT location, tile_x, tile_y FROM user_furniture WHERE user_id = ? AND item_code = "server_rack"', [$userId]) as $r) {
            $own["{$r['location']},{$r['tile_x']},{$r['tile_y']}"] = true;
        }
        $racked = 0;
        foreach (Db::all('SELECT id, location, tile_x, tile_y FROM devices WHERE user_id = ? AND rack_u IS NOT NULL', [$userId]) as $d) {
            if (!isset($own["{$d['location']},{$d['tile_x']},{$d['tile_y']}"])) {
                self::evictDevice($userId, (int) $d['id']);
                $racked++;
            }
        }
        // the garage shelf moved along: what stood on it moves too, if there's room
        foreach (self::SHELF_MOVES as [$ox, $oy, $nx, $ny]) {
            if (!Db::one('SELECT 1 FROM devices WHERE user_id = ? AND location = "garage" AND tile_x = ? AND tile_y = ? AND rack_u IS NULL', [$userId, $nx, $ny])) {
                Db::exec('UPDATE devices SET tile_x = ?, tile_y = ? WHERE user_id = ? AND location = "garage" AND tile_x = ? AND tile_y = ? AND rack_u IS NULL AND fixed = 0',
                    [$nx, $ny, $userId, $ox, $oy]);
            }
        }
        $earners = (int) Db::one('SELECT COUNT(*) n FROM staff WHERE user_id = ? AND role = "earner"', [$userId])['n'];
        Db::exec('DELETE FROM staff WHERE user_id = ? AND role = "earner"', [$userId]);
        Db::exec('DELETE FROM staff_candidates WHERE user_id = ? AND role = "earner"', [$userId]);
        // the desk computer in every place the player has
        Starter::placeFixtures($userId, 'garage');
        foreach (Db::all('SELECT location FROM user_locations WHERE user_id = ?', [$userId]) as $l) {
            Starter::placeFixtures($userId, $l['location']);
        }
        $said = [];
        if ($refund > 0) {
            $said[] = sprintf('Laptops, desktops, office desks and the gear that earned on the floor (phones, IoT) are gone: you got %s credits back for them', Money::short($refund));
        }
        if ($racked) {
            $said[] = sprintf('the office and datacentre’s built-in racks were taken out, so the %d %s mounted in them %s in your inventory (put racks anywhere on the floor now)', $racked, $racked === 1 ? 'device' : 'devices', $racked === 1 ? 'is' : 'are');
        }
        if ($earners) {
            $said[] = sprintf('your %d desk %s moved on, so their salaries stop', $earners, $earners === 1 ? 'worker' : 'workers');
        }
        Rules::log($userId, 'info', 'Money now comes only from servers in racks. ' . ($said ? ucfirst(implode('; ', $said)) . '.' : 'Each place is a workshop and a server floor, with your computer on the desk.'));
    }

    /**
     * Version 8: ready-made servers, storage and GPU rigs got a power inlet, and run only once it's cabled
     * to the rack's PDU. Each one already in a rack is plugged into a free outlet on its PDU, so nothing
     * goes dark. Hand-built servers always needed their cable, so they're left as they are.
     */
    private static function migrate8(int $userId): void
    {
        $outlets = array_column(array_filter(json_decode((string) Db::one('SELECT ports FROM item_types WHERE code = ?', [Racks::PDU])['ports'], true),
            fn ($p) => ($p['role'] ?? '') === 'outlet'), 'name');
        $plugged = 0;
        foreach (Racks::unplugged($userId) as $id => $_) {
            if (Servers::isBuilt($id)) {
                continue;
            }
            $d = Db::one('SELECT location, tile_x, tile_y FROM devices WHERE id = ?', [$id]);
            $pdu = Db::one('SELECT id FROM devices WHERE user_id = ? AND location = ? AND tile_x = ? AND tile_y = ? AND item_code = ? AND rack_u IS NOT NULL',
                [$userId, $d['location'], $d['tile_x'], $d['tile_y'], Racks::PDU]);
            if ($pdu === null) {
                continue;
            }
            $pid = (int) $pdu['id'];
            $used = array_merge(
                array_column(Db::all('SELECT a_port p FROM cables WHERE a_device_id = ?', [$pid]), 'p'),
                array_column(Db::all('SELECT b_port p FROM cables WHERE b_device_id = ?', [$pid]), 'p'),
            );
            $free = array_values(array_diff($outlets, $used))[0] ?? null;
            if ($free === null) {
                continue;
            }
            Db::exec('INSERT INTO cables (user_id, cable_code, a_device_id, a_port, b_device_id, b_port, status) VALUES (?, "power", ?, "PWR", ?, ?, "up")', [$userId, $id, $pid, $free]);
            $plugged++;
        }
        if ($plugged) {
            Rules::log($userId, 'info', sprintf('Servers have a power inlet now, like real ones: %d of yours %s plugged into %s rack’s PDU for you. New ones need a power cable from PWR to an outlet on the PDU.',
                $plugged, $plugged === 1 ? 'was' : 'were', $plugged === 1 ? 'its' : 'their'));
        }
    }

    /** Walls and built-in furniture in a place: where nothing can stand. */
    public static function solid(string $location): array
    {
        return Layout::wallTiles($location) + Layout::furnitureBlocked($location);
    }

    /** Does any of the [x, y] tiles fall in the "x,y" => true set? */
    private static function hits(array $set, array $tiles): bool
    {
        foreach ($tiles as [$x, $y]) {
            if (isset($set["$x,$y"])) {
                return true;
            }
        }
        return false;
    }

    /** Takes a device off the map: its cables, modules, GPU card and the device itself go to the inventory. Returns its label. */
    private static function evictDevice(int $userId, int $deviceId): string
    {
        $d = Db::one('SELECT id, item_code, label, gpu_card, modules FROM devices WHERE id = ? AND user_id = ?', [$deviceId, $userId]);
        if ($d === null) {
            return '';
        }
        foreach (Db::all('SELECT id, cable_code FROM cables WHERE a_device_id = ? OR b_device_id = ?', [$deviceId, $deviceId]) as $c) {
            Db::exec('DELETE FROM cables WHERE id = ?', [$c['id']]);
            Rules::giveItem($userId, $c['cable_code']);
        }
        foreach (array_filter([$d['gpu_card'], ...Racks::moduleList($d['modules'])]) as $part) {
            Rules::giveItem($userId, $part);
        }
        $built = Servers::isBuilt($deviceId); // a hand-built server stays whole, on the parts shelf
        Db::exec('DELETE FROM devices WHERE id = ?', [$deviceId]);
        if (!$built) {
            Rules::giveItem($userId, $d['item_code']);
        }
        return $d['label'];
    }
}
