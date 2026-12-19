-- NetForge: a workshop and a computer in every place, and money only from servers in racks.
-- Run after schema_servers.sql. Safe to run more than once.
--
-- Every place has a workbench (build servers) and a desk with your computer on it (learn, shop,
-- manage everything). Laptops, desktop PCs and office desks are gone: what earns is gear mounted
-- in a rack. Console cables plug into the desk computer, which runs the CLI for routers and switches.
-- Players who had laptops, PCs or desks get what they paid back (src/MapMigration.php, version 7).
SET NAMES utf8mb4;
USE netforge;

/* ---------- the desk computer: a fixture in every place, with console ports ---------- */
INSERT INTO item_types (code, name, category, sprite, label_prefix, slot_kinds, height, rack_u, ports, description, max_tier, shop_group) VALUES
 ('desk_pc', 'Desk computer', 'device', 'deskpc', 'Desk', NULL, 1, 1,
  '[{"name":"Con0","kind":"console"},{"name":"Con1","kind":"console"},{"name":"Con2","kind":"console"},{"name":"Con3","kind":"console"}]',
  'Your computer. Learn, shop and run everything from it. Plug a console cable from a router or switch into it to configure that device.', 1, 'end')
ON DUPLICATE KEY UPDATE name = VALUES(name), category = VALUES(category), sprite = VALUES(sprite), label_prefix = VALUES(label_prefix),
  slot_kinds = VALUES(slot_kinds), ports = VALUES(ports), description = VALUES(description), shop_group = VALUES(shop_group);
UPDATE item_types SET income_per_sec = 0, power_w = 0 WHERE code = 'desk_pc';

/* ---------- legacy gear: laptops, desktops, office desks, their Wi-Fi cards, and the phones, printers, ----------
   TVs and IoT gear that earned standing on the floor. Only rack gear earns now. They leave the shop here,
   and their item types go once nobody holds any: on a fresh install straight away, on an existing one after
   tools/cleanup-legacy.php has refunded the players (it runs the same delete). */
DELETE FROM shop_items WHERE item_code IN ('laptop', 'pc', 'work_laptop', 'desk_kit', 'wmp300n', 'wpc300n', 'smartphone', 'printer', 'tablet', 'smart_tv', 'ip_phone', 'iot_light', 'iot_plug', 'iot_thermo', 'iot_waste', 'iot_env', 'iot_parking', 'iot_street', 'iot_traffic', 'iot_plc');
DELETE FROM user_wishlist WHERE item_code IN ('laptop', 'pc', 'work_laptop', 'desk_kit', 'wmp300n', 'wpc300n', 'smartphone', 'printer', 'tablet', 'smart_tv', 'ip_phone', 'iot_light', 'iot_plug', 'iot_thermo', 'iot_waste', 'iot_env', 'iot_parking', 'iot_street', 'iot_traffic', 'iot_plc');
DELETE t FROM item_types t WHERE t.code IN ('laptop', 'pc', 'work_laptop', 'desk_kit', 'wmp300n', 'wpc300n', 'smartphone', 'printer', 'tablet', 'smart_tv', 'ip_phone', 'iot_light', 'iot_plug', 'iot_thermo', 'iot_waste', 'iot_env', 'iot_parking', 'iot_street', 'iot_traffic', 'iot_plc')
  AND NOT EXISTS (SELECT 1 FROM devices d WHERE d.item_code = t.code)
  AND NOT EXISTS (SELECT 1 FROM inventory i WHERE i.item_code = t.code);

/* ---------- no more desk workers; and map size lives in layout.json ---------- */
DELETE FROM staff WHERE role = 'earner';
DELETE FROM staff_candidates WHERE role = 'earner';
ALTER TABLE staff MODIFY role ENUM('security','technician','admin') NOT NULL;
ALTER TABLE staff_candidates MODIFY role ENUM('security','technician','admin') NOT NULL;
DELETE FROM game_config WHERE name IN ('map_width', 'map_height');

/* ---------- racks: cheap, from the start, and they go on any open floor ---------- */
UPDATE shop_items SET price = 25000, unlock_level = 1 WHERE item_code = 'server_rack';
UPDATE item_types SET description = 'An empty 12U rack cabinet. Place it on any open floor, then mount gear in it: a PDU first, so it has power.' WHERE code = 'server_rack';
-- the rack bundle (rack, PDU, rack switch and cables) comes down with it, still cheaper than its parts (32.7k)
UPDATE shop_items SET price = 30000, unlock_level = 1 WHERE item_code = 'bundle_rack' AND seller IS NULL;

UPDATE badges SET description = 'Install an operating system on a server you built.', icon = 'ti-disc' WHERE code = 'first_boot';

/* ---------- the start: enough for the Starter server bundle ---------- */
UPDATE game_config SET value = '10000', note = 'Credits a new player starts with: enough for the Starter server bundle. After that, money comes from servers in racks.' WHERE name = 'start_credits';

/* ---------- objectives: the first server first, then the router, then learning ---------- */
DELETE FROM objectives WHERE goal LIKE '%"laptop"%';
UPDATE objectives SET sort_order = 10, title = 'Buy the Starter server bundle (Shop, on your computer)' WHERE goal LIKE '%"step":"parts"%';
UPDATE objectives SET sort_order = 11, title = 'Build the server at the workbench (N)' WHERE goal LIKE '%"step":"built"%';
UPDATE objectives SET sort_order = 12 WHERE goal LIKE '%"step":"os"%';
UPDATE objectives SET sort_order = 13 WHERE goal LIKE '%"step":"app"%';
UPDATE objectives SET sort_order = 14 WHERE goal LIKE '%"step":"online"%';
UPDATE objectives SET sort_order = 20, title = 'Buy a home router and put it on the shelf' WHERE goal LIKE '%"type":"place","item":"home_router"%';
UPDATE objectives SET sort_order = 21, title = 'Unplug your rack switch from the ISP box, then cable the ISP box to the router’s WAN port' WHERE goal LIKE '%"a":"isp_box","b":"home_router"%';
INSERT INTO objectives (sort_order, title, goal)
  SELECT 22, 'Crossover from a router LAN port to your rack switch, so your server is back online', '{"type":"link","a":"home_router","b":"switch_mini","cable":"crossover"}'
  FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM objectives WHERE goal LIKE '%"a":"home_router","b":"switch_mini"%');
UPDATE objectives SET sort_order = 30, title = 'Open Learn on your computer and finish your first lesson' WHERE goal LIKE '%"type":"level"%';

/* ---------- the learning streak pays out: a 7-day cycle, once a day (src/Progress/Streak.php) ---------- */
CREATE TABLE IF NOT EXISTS streak_rewards (
  user_id    INT UNSIGNED NOT NULL,
  day        DATE NOT NULL,
  streak_day TINYINT UNSIGNED NOT NULL,
  credits    BIGINT UNSIGNED NOT NULL,
  xp         INT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id, day),
  CONSTRAINT fk_streak_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

/* ---------- servers have two network ports (and the factory-built ones a management port), like real ones,
   and a power inlet (C14) that needs a power cable to the rack's PDU before the server runs (src/Racks.php).
   Existing cables are all on Eth0 and keep working; existing servers get plugged in by MapMigration version 8. ---------- */
UPDATE item_types SET ports = '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Eth1","kind":"copper","role":"mdi"},{"name":"Mgmt","kind":"copper","role":"mdi"},{"name":"PWR","kind":"power","role":"inlet"}]' WHERE code IN ('server', 'srv_dhcp', 'srv_dns', 'srv_email', 'srv_file', 'srv_db', 'nas');
UPDATE item_types SET ports = '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Eth1","kind":"copper","role":"mdi"},{"name":"Mgmt","kind":"copper","role":"mdi"},{"name":"Fc0","kind":"fiber"},{"name":"Fc1","kind":"fiber"},{"name":"PWR","kind":"power","role":"inlet"}]' WHERE code = 'san';
UPDATE item_types SET ports = '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Eth1","kind":"copper","role":"mdi"},{"name":"Gi0/0","kind":"fiber"},{"name":"PWR","kind":"power","role":"inlet"}]' WHERE code IN ('gpu_rig_budget', 'gpu_rig_std', 'gpu_rig_pro');
UPDATE item_types SET ports = '[{"name":"Gi0/0","kind":"copper","role":"mdi"},{"name":"Gi0/1","kind":"copper","role":"mdix"},{"name":"Gi0/2","kind":"copper","role":"mdix"},{"name":"Gi0/3","kind":"copper","role":"mdix"},{"name":"PWR","kind":"power","role":"inlet"}]' WHERE code = 'load_balancer';
UPDATE item_types SET ports = '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Eth1","kind":"copper","role":"mdi"},{"name":"PWR","kind":"power","role":"inlet"}]' WHERE code = 'chassis_1u';
UPDATE item_types SET ports = '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Eth1","kind":"copper","role":"mdi"},{"name":"Gi0","kind":"fiber"},{"name":"PWR","kind":"power","role":"inlet"}]' WHERE code IN ('chassis_2u', 'chassis_4u');
UPDATE item_types SET description = REPLACE(description, '4 drive bays', '2 network ports, 4 drive bays') WHERE code = 'chassis_1u' AND description NOT LIKE '%network ports%';

/* ---------- staff: principals (level 5) have a weekly ability (src/Staff.php), and a security principal can
   save the learning streak: the day they covered counts as learned. ---------- */
ALTER TABLE staff ADD COLUMN IF NOT EXISTS ability_used_at DATETIME NULL;
CREATE TABLE IF NOT EXISTS streak_saves (
  user_id  INT UNSIGNED NOT NULL,
  day      DATE NOT NULL,
  staff_id INT UNSIGNED NULL,
  PRIMARY KEY (user_id, day),
  CONSTRAINT fk_streak_save_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
