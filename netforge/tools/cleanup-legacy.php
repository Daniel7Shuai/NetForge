<?php
declare(strict_types=1);

// Clears out gear that isn't in the game any more (laptops, desktops, office desks, phones,
// IoT gear that earned on the floor, the desktop and laptop Wi-Fi cards) from an existing database.
// Run once after importing database/schema_workplace.sql:
//   C:\xampp\php\php.exe tools/cleanup-legacy.php
// Every student's save is brought up to date first, then anything legacy still held by anyone is
// refunded at its old shop price, and the old item types are deleted. Safe to run again.

$_SERVER['REQUEST_METHOD'] = 'CLI';
require __DIR__ . '/../src/bootstrap.php';

use NetForge\Db;
use NetForge\MapMigration;
use NetForge\Money;
use NetForge\Rules;

$codes = array_keys(MapMigration::REFUNDS);
$in = implode(',', array_fill(0, count($codes), '?'));

$students = 0;
$refunded = [];
foreach (Db::all('SELECT id, username, role FROM users ORDER BY id') as $u) {
    $id = (int) $u['id'];
    if ($u['role'] === 'student') {
        MapMigration::run($id);
        $students++;
    }
    $credits = Db::transaction(fn () => MapMigration::refundLegacy($id));
    if ($credits > 0) {
        $refunded[] = "{$u['username']} (" . Money::short($credits) . ')';
        if ($u['role'] === 'student') {
            Rules::log($id, 'info', sprintf('Gear that isn’t in the game any more was refunded: %s credits.', Money::short($credits)));
        }
    }
}

$shop = Db::exec("DELETE FROM shop_items WHERE item_code IN ($in)", $codes);
$types = Db::exec("DELETE t FROM item_types t WHERE t.code IN ($in)
    AND NOT EXISTS (SELECT 1 FROM devices d WHERE d.item_code = t.code)
    AND NOT EXISTS (SELECT 1 FROM inventory i WHERE i.item_code = t.code)", $codes);
$left = array_column(Db::all("SELECT code FROM item_types WHERE code IN ($in)", $codes), 'code');

printf("Brought %d student saves up to date.\n", $students);
printf("Refunded: %s\n", $refunded ? implode(', ', $refunded) : 'nobody held any');
printf("Removed %d shop rows and %d old item types.\n", $shop, $types);
if ($left) {
    printf("Still in use, so kept: %s\n", implode(', ', $left));
    exit(1);
}
echo "No legacy gear left.\n";
