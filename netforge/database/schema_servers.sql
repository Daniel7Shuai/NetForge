-- NetForge: servers you build by hand.
-- Run after schema_staff.sql (or on top of netforge-fixed.sql). Safe to run more than once.
--
-- The loop: buy parts (or a bundle), fit them in a chassis on the workbench, install an operating
-- system, pick what the server hosts, then rack it and plug in its power and network cables.
-- What it earns comes from the parts in it (src/Servers.php).
SET NAMES utf8mb4;
USE netforge;

ALTER TABLE item_types MODIFY COLUMN category ENUM('device','cable','part','furniture','company','upgrade','bundle') NOT NULL;
-- part_kind: what a server part is. spec: its numbers (JSON), or a bundle's contents as {"item code": how many}.
ALTER TABLE item_types ADD COLUMN IF NOT EXISTS part_kind ENUM('chassis','board','cpu','ram','drive','gpu') NULL;
ALTER TABLE item_types ADD COLUMN IF NOT EXISTS spec VARCHAR(500) NULL;

/* ---------- hand-built servers ----------
   One row per server. It's on the workbench (on_bench), on the parts shelf, or in a rack: then device_id is
   its device on the map. parts: {"board":code,"cpu":code,"ram":[codes by slot],"drive":[],"m2":[],"gpu":[]}.
   boot: the slot its operating system is on ("drive:0"), so pulling that drive loses the system. */
CREATE TABLE IF NOT EXISTS server_builds (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id    INT UNSIGNED NOT NULL,
  name       VARCHAR(32) NOT NULL,
  chassis    VARCHAR(32) NOT NULL,
  parts      TEXT NOT NULL,
  os         VARCHAR(16) NULL,
  boot       VARCHAR(12) NULL,
  app        VARCHAR(16) NULL,
  on_bench   TINYINT(1) NOT NULL DEFAULT 0,
  device_id  INT UNSIGNED NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_build_name (user_id, name),
  UNIQUE KEY uq_build_device (device_id),
  CONSTRAINT fk_build_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_build_device FOREIGN KEY (device_id) REFERENCES devices (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

/* ---------- parts ----------
   Boards and CPUs come in two socket families, S1 (Novix) and P1 (Paralon), and RAM in DDR4 and DDR5: they have to match.
   A CPU's load is how many web customers it can serve; w is watts. */
INSERT INTO item_types (code, name, category, sprite, label_prefix, slot_kinds, height, rack_u, ports, description, max_tier, shop_group, part_kind, spec) VALUES
 ('chassis_1u', 'Slim 1U chassis', 'part', 'srv1u', 'Server', 'rack', 1, 1,
  '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"PWR","kind":"power","role":"inlet"}]',
  'An empty server case with its power supply built in. 1U, 4 drive bays, room for 1 slim GPU.', 1, 'parts', 'chassis', '{"u":1,"bays":4,"gpu":1,"w":30}'),
 ('chassis_2u', 'Deep 2U chassis', 'part', 'srv2u', 'Server', 'rack', 1, 2,
  '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Gi0","kind":"fiber"},{"name":"PWR","kind":"power","role":"inlet"}]',
  'Room for the big boards. 2U, 12 drive bays, 2 full-size GPUs, a fibre port.', 1, 'parts', 'chassis', '{"u":2,"bays":12,"gpu":2,"w":60}'),
 ('chassis_4u', 'Heavy 4U chassis', 'part', 'srv4u', 'Server', 'rack', 1, 4,
  '[{"name":"Eth0","kind":"copper","role":"mdi"},{"name":"Gi0","kind":"fiber"},{"name":"PWR","kind":"power","role":"inlet"}]',
  'For storage and AI. 4U, 24 drive bays, 4 full-size GPUs, a fibre port.', 1, 'parts', 'chassis', '{"u":4,"bays":24,"gpu":4,"w":120}')
ON DUPLICATE KEY UPDATE name = VALUES(name), category = VALUES(category), sprite = VALUES(sprite), label_prefix = VALUES(label_prefix), slot_kinds = VALUES(slot_kinds),
  rack_u = VALUES(rack_u), ports = VALUES(ports), description = VALUES(description), max_tier = VALUES(max_tier), shop_group = VALUES(shop_group), part_kind = VALUES(part_kind), spec = VALUES(spec);

INSERT INTO item_types (code, name, category, sprite, description, max_tier, shop_group, part_kind, spec) VALUES
 ('board_s2', 'Ferrum B2 board (S1)', 'part', 'part_board', 'Motherboard. Socket S1, DDR4, 2 RAM slots, 1 M.2 slot, 1 GPU slot.', 1, 'parts', 'board', '{"socket":"S1","ddr":"DDR4","ram":2,"m2":1,"gpu":1,"u":1,"w":15}'),
 ('board_p2', 'Ferrum B2 board (P1)', 'part', 'part_board', 'Motherboard. Socket P1, DDR4, 2 RAM slots, 1 M.2 slot, 1 GPU slot.', 1, 'parts', 'board', '{"socket":"P1","ddr":"DDR4","ram":2,"m2":1,"gpu":1,"u":1,"w":15}'),
 ('board_s4', 'Ferrum B4 board (S1)', 'part', 'part_board', 'Motherboard. Socket S1, DDR4, 4 RAM slots, 2 M.2 slots, 1 GPU slot.', 1, 'parts', 'board', '{"socket":"S1","ddr":"DDR4","ram":4,"m2":2,"gpu":1,"u":1,"w":20}'),
 ('board_p4', 'Ferrum B4 board (P1)', 'part', 'part_board', 'Motherboard. Socket P1, DDR4, 4 RAM slots, 2 M.2 slots, 1 GPU slot.', 1, 'parts', 'board', '{"socket":"P1","ddr":"DDR4","ram":4,"m2":2,"gpu":1,"u":1,"w":20}'),
 ('board_s8', 'Ferrum X8 board (S1)', 'part', 'part_board', 'Full-size board: needs a 2U or bigger chassis. Socket S1, DDR5, 8 RAM slots, 4 M.2 slots, 4 GPU slots.', 1, 'parts', 'board', '{"socket":"S1","ddr":"DDR5","ram":8,"m2":4,"gpu":4,"u":2,"w":40}'),
 ('board_p8', 'Ferrum X8 board (P1)', 'part', 'part_board', 'Full-size board: needs a 2U or bigger chassis. Socket P1, DDR5, 8 RAM slots, 4 M.2 slots, 4 GPU slots.', 1, 'parts', 'board', '{"socket":"P1","ddr":"DDR5","ram":8,"m2":4,"gpu":4,"u":2,"w":40}'),
 ('cpu_s4',  'Novix N4',  'part', 'part_cpu', 'CPU, socket S1. 4 cores, 8 threads.', 1, 'parts', 'cpu', '{"socket":"S1","cores":4,"load":16,"w":35}'),
 ('cpu_p4',  'Paralon P4',  'part', 'part_cpu', 'CPU, socket P1. 4 cores, 8 threads.', 1, 'parts', 'cpu', '{"socket":"P1","cores":4,"load":15,"w":32}'),
 ('cpu_s8',  'Novix N8',  'part', 'part_cpu', 'CPU, socket S1. 8 cores, 16 threads.', 1, 'parts', 'cpu', '{"socket":"S1","cores":8,"load":40,"w":65}'),
 ('cpu_p8',  'Paralon P8',  'part', 'part_cpu', 'CPU, socket P1. 8 cores, 16 threads.', 1, 'parts', 'cpu', '{"socket":"P1","cores":8,"load":38,"w":60}'),
 ('cpu_s16', 'Novix N16', 'part', 'part_cpu', 'CPU, socket S1. 16 cores, 32 threads.', 1, 'parts', 'cpu', '{"socket":"S1","cores":16,"load":160,"w":120}'),
 ('cpu_p16', 'Paralon P16', 'part', 'part_cpu', 'CPU, socket P1. 16 cores, 32 threads.', 1, 'parts', 'cpu', '{"socket":"P1","cores":16,"load":150,"w":105}'),
 ('cpu_s32', 'Novix N32', 'part', 'part_cpu', 'CPU, socket S1. 32 cores, 64 threads.', 1, 'parts', 'cpu', '{"socket":"S1","cores":32,"load":700,"w":205}'),
 ('cpu_p32', 'Paralon P32', 'part', 'part_cpu', 'CPU, socket P1. 32 cores, 64 threads.', 1, 'parts', 'cpu', '{"socket":"P1","cores":32,"load":660,"w":180}'),
 ('cpu_s64', 'Novix N64', 'part', 'part_cpu', 'CPU, socket S1. 64 cores, 128 threads.', 1, 'parts', 'cpu', '{"socket":"S1","cores":64,"load":2600,"w":350}'),
 ('cpu_p64', 'Paralon P64', 'part', 'part_cpu', 'CPU, socket P1. 64 cores, 128 threads.', 1, 'parts', 'cpu', '{"socket":"P1","cores":64,"load":2450,"w":310}'),
 ('ram_4',   '4 GB DDR4',   'part', 'part_ram', 'One 4 GB DDR4 memory stick.', 1, 'parts', 'ram', '{"ddr":"DDR4","gb":4,"w":3}'),
 ('ram_8',   '8 GB DDR4',   'part', 'part_ram', 'One 8 GB DDR4 memory stick.', 1, 'parts', 'ram', '{"ddr":"DDR4","gb":8,"w":3}'),
 ('ram_16',  '16 GB DDR4',  'part', 'part_ram', 'One 16 GB DDR4 memory stick.', 1, 'parts', 'ram', '{"ddr":"DDR4","gb":16,"w":4}'),
 ('ram_32',  '32 GB DDR4',  'part', 'part_ram', 'One 32 GB DDR4 memory stick.', 1, 'parts', 'ram', '{"ddr":"DDR4","gb":32,"w":5}'),
 ('ram_64',  '64 GB DDR5',  'part', 'part_ram', 'One 64 GB DDR5 memory stick, for the X8 boards.', 1, 'parts', 'ram', '{"ddr":"DDR5","gb":64,"w":7}'),
 ('ram_128', '128 GB DDR5', 'part', 'part_ram', 'One 128 GB DDR5 memory stick, for the X8 boards.', 1, 'parts', 'ram', '{"ddr":"DDR5","gb":128,"w":9}'),
 ('hdd_1',   '1 TB hard drive',  'part', 'part_hdd', 'A hard drive: roomy and cheap, but slow. Goes in a drive bay.', 1, 'parts', 'drive', '{"type":"hdd","tb":1,"w":8}'),
 ('hdd_4',   '4 TB hard drive',  'part', 'part_hdd', 'A hard drive: roomy and cheap, but slow. Goes in a drive bay.', 1, 'parts', 'drive', '{"type":"hdd","tb":4,"w":8}'),
 ('hdd_12',  '12 TB hard drive', 'part', 'part_hdd', 'A hard drive: roomy and cheap, but slow. Goes in a drive bay.', 1, 'parts', 'drive', '{"type":"hdd","tb":12,"w":9}'),
 ('hdd_24',  '24 TB hard drive', 'part', 'part_hdd', 'A hard drive: roomy and cheap, but slow. Goes in a drive bay.', 1, 'parts', 'drive', '{"type":"hdd","tb":24,"w":10}'),
 ('ssd_1',   '1 TB SSD',  'part', 'part_ssd', 'A solid-state drive: fast, no moving parts. Goes in a drive bay.', 1, 'parts', 'drive', '{"type":"ssd","tb":1,"w":4}'),
 ('ssd_4',   '4 TB SSD',  'part', 'part_ssd', 'A solid-state drive: fast, no moving parts. Goes in a drive bay.', 1, 'parts', 'drive', '{"type":"ssd","tb":4,"w":5}'),
 ('nvme_1',  '1 TB NVMe', 'part', 'part_nvme', 'The fastest storage. Plugs into an M.2 slot on the board, not a drive bay.', 1, 'parts', 'drive', '{"type":"nvme","tb":1,"w":6}'),
 ('nvme_4',  '4 TB NVMe', 'part', 'part_nvme', 'The fastest storage. Plugs into an M.2 slot on the board, not a drive bay.', 1, 'parts', 'drive', '{"type":"nvme","tb":4,"w":8}'),
 ('gpu_slim', 'Voxel S1 GPU', 'part', 'gpucard', 'A slim GPU for AI hosting. Fits any chassis, even 1U.', 1, 'parts', 'gpu', '{"ai":8,"u":1,"w":75}'),
 ('gpu_mid',  'Voxel M2 GPU', 'part', 'gpucard', 'A full-size GPU for AI hosting. Needs a 2U or bigger chassis.', 1, 'parts', 'gpu', '{"ai":36,"u":2,"w":200}'),
 ('gpu_big',  'Voxel X3 GPU', 'part', 'gpucard', 'A datacentre GPU for AI hosting. Needs a 2U or bigger chassis.', 1, 'parts', 'gpu', '{"ai":110,"u":2,"w":300}')
ON DUPLICATE KEY UPDATE name = VALUES(name), category = VALUES(category), sprite = VALUES(sprite), description = VALUES(description), max_tier = VALUES(max_tier),
  shop_group = VALUES(shop_group), part_kind = VALUES(part_kind), spec = VALUES(spec);

-- the GPU sellers' cards fit hand-built servers too (they still fit the factory-built web server)
UPDATE item_types SET part_kind = 'gpu', spec = '{"ai":160,"u":2,"w":300}', description = 'Fits a hand-built 2U or 4U server for AI hosting, or boosts a factory-built web server by 45%.' WHERE code = 'gpu_card_budget';
UPDATE item_types SET part_kind = 'gpu', spec = '{"ai":210,"u":2,"w":350}', description = 'Fits a hand-built 2U or 4U server for AI hosting, or boosts a factory-built web server by 60%.' WHERE code = 'gpu_card_std';
UPDATE item_types SET part_kind = 'gpu', spec = '{"ai":250,"u":2,"w":400}', description = 'Fits a hand-built 2U or 4U server for AI hosting, or boosts a factory-built web server by 70%.' WHERE code = 'gpu_card_pro';

/* ---------- power cables, the PDU's outlets, and a first rack switch ---------- */
INSERT INTO item_types (code, name, category, sprite, cable_kind, description, shop_group) VALUES
 ('power', 'Power cable', 'cable', 'coil', 'power', 'Runs from a server''s PWR inlet to an outlet on the PDU in its rack. A hand-built server is off without one.', 'cable')
ON DUPLICATE KEY UPDATE name = VALUES(name), cable_kind = VALUES(cable_kind), description = VALUES(description);

INSERT INTO item_types (code, name, category, sprite, label_prefix, slot_kinds, height, ports, description, max_tier, shop_group, boost_pct, power_w) VALUES
 ('switch_mini', '8-port rack switch', 'device', 'switch1u', 'SW', 'shelf,rack', 1,
  '[{"name":"Fa0/1","kind":"copper","role":"mdix"},{"name":"Fa0/2","kind":"copper","role":"mdix"},{"name":"Fa0/3","kind":"copper","role":"mdix"},{"name":"Fa0/4","kind":"copper","role":"mdix"},{"name":"Fa0/5","kind":"copper","role":"mdix"},{"name":"Fa0/6","kind":"copper","role":"mdix"},{"name":"Fa0/7","kind":"copper","role":"mdix"},{"name":"Fa0/8","kind":"copper","role":"mdix"}]',
  'A simple starter switch: 8x FastEthernet, nothing to configure. Boosts every device behind it.', 3, 'network', 10, 20)
ON DUPLICATE KEY UPDATE name = VALUES(name), ports = VALUES(ports), description = VALUES(description), boost_pct = VALUES(boost_pct), power_w = VALUES(power_w);

UPDATE item_types SET
  ports = '[{"name":"Out1","kind":"power","role":"outlet"},{"name":"Out2","kind":"power","role":"outlet"},{"name":"Out3","kind":"power","role":"outlet"},{"name":"Out4","kind":"power","role":"outlet"},{"name":"Out5","kind":"power","role":"outlet"},{"name":"Out6","kind":"power","role":"outlet"},{"name":"Out7","kind":"power","role":"outlet"},{"name":"Out8","kind":"power","role":"outlet"}]',
  description = 'Power Distribution Unit, 8 outlets. A rack needs one before any of its gear runs, and each server you build plugs into an outlet.'
 WHERE code = 'pdu';

/* ---------- bundles ---------- */
INSERT INTO item_types (code, name, category, sprite, description, shop_group, spec) VALUES
 ('bundle_start', 'Starter server bundle', 'bundle', 'srv1u', 'Everything for your first server: 1U chassis, board, CPU, 8 GB RAM, 1 TB drive, a PDU, a rack switch and the cables.', 'bundles',
  '{"chassis_1u":1,"board_s2":1,"cpu_s4":1,"ram_8":1,"hdd_1":1,"pdu":1,"switch_mini":1,"copper":1,"crossover":1,"power":1}'),
 ('bundle_server', 'New server bundle', 'bundle', 'srv1u', 'One more server: 1U chassis, board, CPU, 8 GB RAM, 1 TB drive, a copper and a power cable.', 'bundles',
  '{"chassis_1u":1,"board_s2":1,"cpu_s4":1,"ram_8":1,"hdd_1":1,"copper":1,"power":1}'),
 ('bundle_mid', 'Workhorse bundle', 'bundle', 'srv1u', 'A step up: 1U chassis, 4-slot board, 8-core CPU, 32 GB RAM, 1 TB SSD, a copper and a power cable.', 'bundles',
  '{"chassis_1u":1,"board_s4":1,"cpu_s8":1,"ram_8":4,"ssd_1":1,"copper":1,"power":1}'),
 ('bundle_rack', 'New rack bundle', 'bundle', 'rack', 'A whole new rack: the server rack, a PDU, a rack switch, 3 copper and 4 power cables and a crossover for the uplink.', 'bundles',
  '{"server_rack":1,"pdu":1,"switch_mini":1,"copper":3,"crossover":1,"power":4}')
ON DUPLICATE KEY UPDATE name = VALUES(name), category = VALUES(category), sprite = VALUES(sprite), description = VALUES(description), shop_group = VALUES(shop_group), spec = VALUES(spec);

/* ---------- prices ---------- */
DELETE FROM shop_items WHERE item_code IN ('bundle_start','bundle_server','bundle_mid','bundle_rack','power','switch_mini')
  OR item_code IN (SELECT code FROM item_types WHERE shop_group = 'parts');
INSERT INTO shop_items (item_code, quantity, price, unlock_level, sort_order) VALUES
 ('bundle_start', 1, 9500, 1, 1), ('bundle_server', 1, 8500, 1, 2), ('bundle_mid', 1, 50000, 2, 3), ('bundle_rack', 1, 2450000, 5, 4),
 ('chassis_1u', 1, 2500, 1, 900), ('chassis_2u', 1, 80000, 4, 901), ('chassis_4u', 1, 2000000, 5, 902),
 ('board_s2', 1, 2000, 1, 910), ('board_p2', 1, 2000, 1, 911), ('board_s4', 1, 12000, 2, 912), ('board_p4', 1, 12000, 2, 913), ('board_s8', 1, 250000, 4, 914), ('board_p8', 1, 250000, 4, 915),
 ('cpu_s4', 1, 2600, 1, 920), ('cpu_p4', 1, 2400, 1, 921), ('cpu_s8', 1, 30000, 2, 922), ('cpu_p8', 1, 28000, 2, 923), ('cpu_s16', 1, 350000, 4, 924), ('cpu_p16', 1, 320000, 4, 925),
 ('cpu_s32', 1, 3500000, 5, 926), ('cpu_p32', 1, 3200000, 5, 927), ('cpu_s64', 1, 25000000, 6, 928), ('cpu_p64', 1, 23000000, 6, 929),
 ('ram_4', 1, 600, 1, 930), ('ram_8', 1, 1200, 1, 931), ('ram_16', 1, 6000, 2, 932), ('ram_32', 1, 45000, 3, 933), ('ram_64', 1, 180000, 4, 934), ('ram_128', 1, 1500000, 6, 935),
 ('hdd_1', 1, 1500, 1, 940), ('hdd_4', 1, 12000, 2, 941), ('hdd_12', 1, 60000, 3, 942), ('hdd_24', 1, 400000, 5, 943),
 ('ssd_1', 1, 5000, 1, 944), ('ssd_4', 1, 40000, 3, 945), ('nvme_1', 1, 9000, 2, 946), ('nvme_4', 1, 90000, 4, 947),
 ('gpu_slim', 1, 150000, 3, 950), ('gpu_mid', 1, 2500000, 5, 951), ('gpu_big', 1, 15000000, 6, 952),
 ('power', 3, 600, 1, 12), ('switch_mini', 1, 4000, 1, 25);
-- the first rack is in the garage now, so its PDU is a level 1 buy
UPDATE shop_items SET price = 2000, unlock_level = 1 WHERE item_code = 'pdu';

/* ---------- the desktop moves later ----------
   It's no longer the second step: someone at a desktop looks after the servers in that place, so they earn more. */
UPDATE shop_items SET price = 250000, unlock_level = 4 WHERE item_code = 'pc';
UPDATE item_types SET description = 'A control desk for your servers: with someone at it and online, every rack server in this place earns 10% more (50% at most). In the garage you work one yourself.' WHERE code = 'pc';

/* ---------- objectives: laptop, router, cables, first lesson, then the first server ---------- */
UPDATE objectives SET sort_order = 45 WHERE goal = '{"type":"level","world":0,"level":1}';
INSERT INTO objectives (sort_order, title, goal, reward_credits, reward_xp)
SELECT n.s, n.t, n.g, 0, 0 FROM (
  SELECT 50 s, 'Save up for the Starter server bundle and buy it (Shop, Bundles)' t, '{"type":"build","step":"parts"}' g
  UNION ALL SELECT 51, 'Build the server at the workbench (N)', '{"type":"build","step":"built"}'
  UNION ALL SELECT 52, 'Install an operating system on it', '{"type":"build","step":"os"}'
  UNION ALL SELECT 53, 'Pick what your server hosts', '{"type":"build","step":"app"}'
  UNION ALL SELECT 54, 'Rack it, plug in power and network, and get it online', '{"type":"build","step":"online"}'
) n WHERE NOT EXISTS (SELECT 1 FROM objectives o WHERE o.goal = n.g);
