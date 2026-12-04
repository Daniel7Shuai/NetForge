-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1
-- Generation Time: Dec 01, 2026 at 08:12 AM
-- Server version: 10.4.32-MariaDB
-- PHP Version: 8.2.12

SET FOREIGN_KEY_CHECKS=0;
SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

CREATE DATABASE IF NOT EXISTS `netforge` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `netforge`;

--
-- Database: `netforge`
--

-- --------------------------------------------------------

--
-- Table structure for table `admin_log`
--

CREATE TABLE `admin_log` (
  `id` int(10) UNSIGNED NOT NULL,
  `admin_id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `action` varchar(160) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `attacks`
--

CREATE TABLE `attacks` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `scenario_id` int(10) UNSIGNED NOT NULL,
  `option_order` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`option_order`)),
  `status` enum('incoming','defended','breached') NOT NULL DEFAULT 'incoming',
  `chosen` tinyint(4) DEFAULT NULL,
  `penalty` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `created_at` datetime NOT NULL,
  `expires_at` datetime NOT NULL,
  `resolved_at` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `attack_scenarios`
--

CREATE TABLE `attack_scenarios` (
  `id` int(10) UNSIGNED NOT NULL,
  `type_code` varchar(16) NOT NULL,
  `title` varchar(80) NOT NULL,
  `evidence` text NOT NULL,
  `prompt` varchar(255) NOT NULL,
  `options` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`options`)),
  `explanation` text NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `attack_scenarios`
--

INSERT INTO `attack_scenarios` (`id`, `type_code`, `title`, `evidence`, `prompt`, `options`, `explanation`) VALUES
(1, 'phishing', 'Mailbox full?', 'From: IT Support <helpdesk@netf0rge-support.co>\nSubject: URGENT: your mailbox is full\n\nYour account will be closed in 2 hours.\nVerify now: http://netf0rge-login.example/verify', 'This email just arrived. What do you do?', '[\"Report it as phishing and delete it without clicking\",\"Click the link and sign in to check\",\"Reply and ask whether it’s genuine\",\"Forward it to classmates with the link as a warning\"]', 'Classic phishing: false urgency, a look-alike domain (netf0rge with a zero) and a sign-in link. Never click; report it so others are protected.'),
(2, 'phishing', 'Invoice attached', 'From: accounts@supplier-billing.example\nSubject: Invoice 8812 overdue\nAttachment: Invoice_8812.pdf.exe (412 KB)', 'Which detail gives this away as an attack?', '[\"The attachment is really a program: it ends in .exe\",\"It mentions an invoice number\",\"It was sent to your work address\",\"The attachment is under 1 MB\"]', 'A double extension hides an executable behind “.pdf”. Opening it would run malware. Real invoices are documents, not programs.'),
(3, 'phishing', 'The helpful caller', 'Incoming call: \"Hi, this is your ISP. We’ve detected a fault on your router.\nCan you read me the admin password so we can fix it remotely?\"', 'What’s the safest response?', '[\"Refuse, hang up and call the ISP back on its official number\",\"Give the password, since they’re from the ISP\",\"Give them only half of the password\",\"Give the password, then change it straight after\"]', 'This is vishing (voice phishing). Real providers never ask for your password. Verify by calling a number you already trust.'),
(4, 'port_scan', 'Knock, knock', 'FIREWALL 14:02:11 SYN 203.0.113.45 -> 192.168.1.10:21\nFIREWALL 14:02:11 SYN 203.0.113.45 -> 192.168.1.10:22\nFIREWALL 14:02:11 SYN 203.0.113.45 -> 192.168.1.10:23\nFIREWALL 14:02:12 SYN 203.0.113.45 -> 192.168.1.10:80\nFIREWALL 14:02:12 SYN 203.0.113.45 -> 192.168.1.10:445\nFIREWALL 14:02:12 SYN 203.0.113.45 -> 192.168.1.10:3389', 'One outside address is touching port after port. What’s the best first response?', '[\"Block the source address at the firewall and close every port you don’t use\",\"Turn the router off and on again\",\"Open more ports to confuse the attacker\",\"Ignore it: scans can’t do any harm\"]', 'A port scan maps which services are listening so they can be attacked. Block the scanner and keep only the ports you need open.'),
(5, 'port_scan', 'Website only', 'SCAN RESULT for 192.168.1.10\n21/tcp   open  ftp\n23/tcp   open  telnet\n80/tcp   open  http\n443/tcp  open  https\n3389/tcp open  ms-wbt-server', 'This server only hosts a website. Which ports should stay open?', '[\"80 and 443 only\",\"21, 23, 80 and 443\",\"Every port below 1024\",\"3389 only\"]', 'HTTP (80) and HTTPS (443) are all a web server needs. Every other open port is extra attack surface for the scanner to find.'),
(6, 'port_scan', 'Telnet is listening', 'nmap 192.168.1.1\nPORT    STATE  SERVICE\n23/tcp  open   telnet\n80/tcp  open   http', 'The scan found Telnet open on your router. What should you do?', '[\"Disable Telnet and manage the router over SSH\",\"Move Telnet to a different port number\",\"Leave it: the password protects it\",\"Enable both Telnet and SSH for flexibility\"]', 'Telnet sends everything, passwords included, in plain text. SSH encrypts the session. Turn Telnet off entirely.'),
(7, 'arp_spoof', 'Two gateways?', 'arp -a\n  192.168.1.1     aa-bb-cc-11-22-33   dynamic\n  192.168.1.50    aa-bb-cc-11-22-33   dynamic\n  192.168.1.20    3c-52-82-9f-01-7a   dynamic', 'The gateway and another host share one MAC address. What is this, and what do you do?', '[\"ARP spoofing: isolate the device at .50 and enable Dynamic ARP Inspection\",\"DHCP exhaustion: restart the router\",\"Normal ARP caching: do nothing\",\"A DNS fault: flush the DNS cache\"]', 'A second IP claiming the gateway’s MAC means someone is poisoning ARP caches to sit in the middle. Remove the device and let the switch validate ARP.'),
(8, 'arp_spoof', 'Flood of announcements', 'switch# show log\n%ARP: gratuitous reply 192.168.1.1 is-at de:ad:be:ef:00:01 (Fa0/7)\n%ARP: gratuitous reply 192.168.1.1 is-at de:ad:be:ef:00:01 (Fa0/7)\n%ARP: gratuitous reply 192.168.1.1 is-at de:ad:be:ef:00:01 (Fa0/7)', 'A device on Fa0/7 keeps claiming to be the gateway. Which switch feature stops this?', '[\"Dynamic ARP Inspection\",\"Spanning Tree Protocol\",\"VLAN trunking\",\"Power over Ethernet\"]', 'Dynamic ARP Inspection checks ARP replies against trusted IP-to-MAC bindings and drops forged ones like these.'),
(9, 'arp_spoof', 'The extra hop', 'tracert 8.8.8.8\n  1   <1 ms  192.168.1.66\n  2    1 ms  192.168.1.1\n  3   12 ms  100.64.0.1\nBrowser: \"Your connection is not private\"', 'Traffic now passes through 192.168.1.66 before the gateway. What’s the likely cause?', '[\"A man-in-the-middle using ARP spoofing\",\"An outage at the ISP\",\"The laptop’s disk is full\",\"A wrong DNS server setting\"]', 'An unexpected local first hop plus certificate warnings is the signature of an ARP-spoofing man-in-the-middle.'),
(10, 'syn_flood', 'Half-open everywhere', 'netstat -an | find \"SYN_RECEIVED\" /c\n  48213\nTCP 192.168.1.10:80  198.51.100.7:51234  SYN_RECEIVED\nTCP 192.168.1.10:80  203.0.113.91:40112  SYN_RECEIVED', 'Tens of thousands of connections are stuck half-open. What’s the best mitigation?', '[\"Turn on SYN cookies and rate-limit new connections at the firewall\",\"Raise the connection timeout so they finish\",\"Reboot the web server every few minutes\",\"Switch the website from TCP to UDP\"]', 'A SYN flood fills the server’s backlog with half-open connections. SYN cookies avoid storing them, and rate limiting slows the flood.'),
(11, 'syn_flood', 'Which step is missing?', 'Client -> Server  SYN\nServer -> Client  SYN-ACK\nClient -> Server  ...\n(repeated 40,000 times from different sources)', 'In a SYN flood, which step of the TCP handshake never arrives?', '[\"The final ACK from the client\",\"The first SYN\",\"The server’s SYN-ACK\",\"The FIN that closes the connection\"]', 'The attacker sends SYNs but never the final ACK, so each connection waits half-open and uses up server resources.'),
(12, 'syn_flood', 'Block one address?', 'Top sources (last 60 s):\n  45.33.12.8      1,204 SYN\n  103.77.9.41     1,187 SYN\n  188.9.240.6     1,165 SYN\n  ... 2,980 more addresses', 'Why won’t blocking the top address stop this attack?', '[\"It’s distributed and addresses can be spoofed; filter upstream with the ISP\",\"Firewalls can only block one address at a time\",\"Blocking makes the attacker send more\",\"The top address is actually your own router\"]', 'Thousands of sources means a distributed attack, often with forged addresses. It has to be filtered before it reaches you, usually by the ISP.');

-- --------------------------------------------------------

--
-- Table structure for table `attack_types`
--

CREATE TABLE `attack_types` (
  `code` varchar(16) NOT NULL,
  `name` varchar(40) NOT NULL,
  `unlock_world` tinyint(3) UNSIGNED NOT NULL,
  `enabled` tinyint(1) NOT NULL DEFAULT 1,
  `summary` varchar(160) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `attack_types`
--

INSERT INTO `attack_types` (`code`, `name`, `unlock_world`, `enabled`, `summary`) VALUES
('arp_spoof', 'ARP spoofing', 1, 1, 'Faking MAC-to-IP mappings to intercept local traffic.'),
('phishing', 'Phishing', 0, 1, 'Fake messages that trick people into giving away access.'),
('port_scan', 'Port scan', 0, 1, 'Probing many ports to find services to attack.'),
('syn_flood', 'SYN flood', 2, 1, 'Half-open TCP connections that exhaust a server.');

-- --------------------------------------------------------

--
-- Table structure for table `attempts`
--

CREATE TABLE `attempts` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `question_id` int(10) UNSIGNED NOT NULL,
  `mode` enum('practice','exam','audit','mock') NOT NULL,
  `correct` tinyint(1) NOT NULL,
  `rating_before` smallint(6) NOT NULL,
  `rating_after` smallint(6) NOT NULL,
  `credits` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `xp` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `seconds` smallint(5) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `audit_queue`
--

CREATE TABLE `audit_queue` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `question_id` int(10) UNSIGNED NOT NULL,
  `stage` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `due_on` date NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `badges`
--

CREATE TABLE `badges` (
  `code` varchar(24) NOT NULL,
  `name` varchar(40) NOT NULL,
  `description` varchar(160) NOT NULL,
  `icon` varchar(40) NOT NULL,
  `sort_order` smallint(6) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `badges`
--

INSERT INTO `badges` (`code`, `name`, `description`, `icon`, `sort_order`) VALUES
('auditor', 'Auditor', 'Get 5 Daily Security Audit questions right.', 'ti-shield-check', 90),
('blitz_10', 'Bit flipper', 'Get 10 Binary Blitz questions right.', 'ti-binary', 70),
('cabler', 'Cable guy', 'Have 3 working links at once.', 'ti-plug-connected', 100),
('defender', 'Defender', 'Stop 3 cyber attacks.', 'ti-shield-lock', 110),
('first_boot', 'First boot', 'Set up your laptop on the workbench.', 'ti-device-laptop', 10),
('first_lesson', 'Class is in', 'Complete your first level.', 'ti-book-2', 20),
('fortress', 'Fortress', 'Hold a security rating of A after at least 5 attacks.', 'ti-building-castle', 120),
('online', 'Online', 'Get a device online through the ISP box.', 'ti-world', 30),
('perfect_exam', 'Flawless', 'Score 100% on a topic exam.', 'ti-star', 60),
('shopper', 'Gear up', 'Buy your first piece of equipment.', 'ti-shopping-cart', 40),
('streak_3', 'On a roll', 'Learn on 3 days in a row.', 'ti-flame', 140),
('streak_7', 'Week warrior', 'Learn on 7 days in a row.', 'ti-calendar-star', 150),
('subnet_10', 'Subnetter', 'Get 10 subnet calculator questions right.', 'ti-sitemap', 80),
('team_player', 'Team player', 'Help your guild complete a weekly raid.', 'ti-users-group', 130),
('world_master', 'Topic master', 'Master a topic by passing its exam.', 'ti-certificate', 50);

-- --------------------------------------------------------

--
-- Table structure for table `cables`
--

CREATE TABLE `cables` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `cable_code` varchar(32) NOT NULL,
  `a_device_id` int(10) UNSIGNED NOT NULL,
  `a_port` varchar(16) NOT NULL,
  `b_device_id` int(10) UNSIGNED NOT NULL,
  `b_port` varchar(16) NOT NULL,
  `status` enum('up','down') NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `characters`
--

CREATE TABLE `characters` (
  `code` varchar(32) NOT NULL,
  `name` varchar(40) NOT NULL,
  `role` varchar(80) NOT NULL DEFAULT '',
  `side` enum('left','right') NOT NULL DEFAULT 'left',
  `art` mediumblob DEFAULT NULL,
  `art_mime` varchar(32) DEFAULT NULL,
  `art_updated` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `characters`
--

INSERT INTO `characters` (`code`, `name`, `role`, `side`, `art`, `art_mime`, `art_updated`) VALUES
('broker', 'Vex', 'Grey-market broker', 'right', NULL, NULL, NULL),
('dad', 'Marcus', 'Your dad. Founder and CEO, NetForge', 'left', NULL, NULL, NULL),
('hacker', 'Ghost', 'Hacker', 'right', NULL, NULL, NULL),
('investor', 'Mira', 'Lumen Capital', 'right', NULL, NULL, NULL),
('lucas', 'Lucas', 'CEO, DataTech', 'right', NULL, NULL, NULL),
('reaper', 'Reaper', 'DataTech security', 'right', NULL, NULL, NULL),
('teacher', 'Ada', 'Network teacher', 'left', NULL, NULL, NULL);

-- --------------------------------------------------------

--
-- Table structure for table `company_history`
--

CREATE TABLE `company_history` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `at` datetime NOT NULL,
  `value` bigint(20) UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `devices`
--

CREATE TABLE `devices` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `item_code` varchar(32) NOT NULL,
  `label` varchar(32) NOT NULL,
  `location` varchar(16) NOT NULL DEFAULT 'garage',
  `tile_x` smallint(6) NOT NULL,
  `tile_y` smallint(6) NOT NULL,
  `fixed` tinyint(1) NOT NULL DEFAULT 0,
  `tier` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `gpu_card` varchar(32) DEFAULT NULL,
  `rack_u` tinyint(3) UNSIGNED DEFAULT NULL,
  `modules` varchar(400) DEFAULT NULL,
  `config` longtext DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `devices`
--

INSERT INTO `devices` (`id`, `user_id`, `item_code`, `label`, `location`, `tile_x`, `tile_y`, `fixed`, `tier`, `gpu_card`, `rack_u`, `modules`, `config`) VALUES
(1, 1, 'isp_box', 'ISP-1', 'garage', 10, 1, 1, 1, NULL, NULL, NULL, NULL),
(2, 2, 'isp_box', 'ISP-1', 'garage', 10, 1, 1, 1, NULL, NULL, NULL, NULL);

-- --------------------------------------------------------

--
-- Table structure for table `event_log`
--

CREATE TABLE `event_log` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `kind` varchar(16) NOT NULL,
  `message` varchar(255) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `event_log`
--

INSERT INTO `event_log` (`id`, `user_id`, `kind`, `message`, `created_at`) VALUES
(1, 1, 'info', 'You moved into the garage with a busted laptop. Check your objective.', '2026-12-01 06:57:26'),
(2, 2, 'info', 'You moved into the garage with a busted laptop. Check your objective.', '2026-12-01 06:58:30');

-- --------------------------------------------------------

--
-- Table structure for table `friends`
--

CREATE TABLE `friends` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `friend_id` int(10) UNSIGNED NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `game_config`
--

CREATE TABLE `game_config` (
  `name` varchar(64) NOT NULL,
  `value` varchar(255) NOT NULL,
  `note` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `game_config`
--

INSERT INTO `game_config` (`name`, `value`, `note`) VALUES
('attack_max_minutes', '60', 'Longest gap between attacks, in minutes of play'),
('attack_min_minutes', '20', 'Shortest gap between attacks, in minutes of play'),
('attack_penalty_min', '100', 'Smallest breach penalty in credits'),
('attack_penalty_minutes', '5', 'A breach costs this many minutes of the student\'s income'),
('attack_seconds', '60', 'Time a student has to respond to an attack'),
('attacks_enabled', '1', '1 = random attacks on, 0 = off'),
('event_max_minutes', '10', 'Longest gap between random events, in minutes of play'),
('event_min_minutes', '4', 'Shortest gap between random events (broker, investors), in minutes of play'),
('income_cap_hours', '8', 'Most hours of income that build up while a student is away'),
('investor_walk_income', '50000', 'Income (credits/s) at which an investor is most likely (80%) to walk away when asked for more'),
('layout_version', '2', 'Floor plan version. 2 = the bigger office and datacentre'),
('map_height', '12', 'Grid height in tiles'),
('map_width', '20', 'Grid width in tiles'),
('reset_minutes', '30', 'How long a password reset link works'),
('start_credits', '5000', 'Credits a new player starts with: enough for a home router and cables to get online. After that, money comes from passive income.'),
('xp_per_level', '1000', 'XP needed for each level');

-- --------------------------------------------------------

--
-- Table structure for table `game_events`
--

CREATE TABLE `game_events` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `kind` varchar(16) NOT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `outcome` varchar(16) DEFAULT NULL,
  `amount` bigint(20) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `expires_at` datetime DEFAULT NULL,
  `rounds` tinyint(3) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `gpu_purchases`
--

CREATE TABLE `gpu_purchases` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `shop_id` int(10) UNSIGNED NOT NULL,
  `window` int(10) UNSIGNED NOT NULL,
  `qty` smallint(5) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `guilds`
--

CREATE TABLE `guilds` (
  `id` int(10) UNSIGNED NOT NULL,
  `name` varchar(32) NOT NULL,
  `tag` varchar(5) NOT NULL,
  `motto` varchar(120) NOT NULL DEFAULT '',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `guild_feed`
--

CREATE TABLE `guild_feed` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `guild_id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED DEFAULT NULL,
  `kind` enum('join','leave','share','raid','goal','chat') NOT NULL,
  `message` varchar(255) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `guild_goals`
--

CREATE TABLE `guild_goals` (
  `guild_id` int(10) UNSIGNED NOT NULL,
  `week_start` date NOT NULL,
  `title` varchar(80) NOT NULL,
  `target` smallint(5) UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `guild_members`
--

CREATE TABLE `guild_members` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `guild_id` int(10) UNSIGNED NOT NULL,
  `role` enum('leader','member') NOT NULL DEFAULT 'member',
  `joined_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `inventory`
--

CREATE TABLE `inventory` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `item_code` varchar(32) NOT NULL,
  `quantity` int(10) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `inventory`
--

INSERT INTO `inventory` (`user_id`, `item_code`, `quantity`) VALUES
(1, 'laptop', 1),
(2, 'laptop', 1);

-- --------------------------------------------------------

--
-- Table structure for table `item_types`
--

CREATE TABLE `item_types` (
  `code` varchar(32) NOT NULL,
  `name` varchar(64) NOT NULL,
  `category` enum('device','cable','part','furniture','company','upgrade') NOT NULL,
  `sprite` varchar(32) NOT NULL,
  `label_prefix` varchar(16) DEFAULT NULL,
  `slot_kinds` varchar(64) DEFAULT NULL,
  `width` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `height` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `ports` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`ports`)),
  `cable_kind` varchar(16) DEFAULT NULL,
  `description` varchar(255) DEFAULT NULL,
  `income_per_sec` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `max_tier` tinyint(3) UNSIGNED NOT NULL DEFAULT 3,
  `shield_pct` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `shop_group` varchar(16) NOT NULL DEFAULT 'end',
  `furniture_type` varchar(16) DEFAULT NULL,
  `boost_pct` smallint(5) UNSIGNED NOT NULL DEFAULT 0,
  `radio` enum('none','ap','lap','wlc','client') NOT NULL DEFAULT 'none',
  `site_boost` smallint(5) UNSIGNED NOT NULL DEFAULT 0,
  `rack_u` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `rack_boost` smallint(5) UNSIGNED NOT NULL DEFAULT 0,
  `bays` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `module_for` varchar(200) DEFAULT NULL,
  `module_ports` varchar(400) DEFAULT NULL,
  `module_radio` enum('none','ap','client') NOT NULL DEFAULT 'none',
  `power_w` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `gen_w` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `cool_w` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `bill_cut` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `heat_cut` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `cool_boost` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `facility_for` varchar(60) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `item_types`
--

INSERT INTO `item_types` (`code`, `name`, `category`, `sprite`, `label_prefix`, `slot_kinds`, `width`, `height`, `ports`, `cable_kind`, `description`, `income_per_sec`, `max_tier`, `shield_pct`, `shop_group`, `furniture_type`, `boost_pct`, `radio`, `site_boost`, `rack_u`, `rack_boost`, `bays`, `module_for`, `module_ports`, `module_radio`, `power_w`, `gen_w`, `cool_w`, `bill_cut`, `heat_cut`, `cool_boost`, `facility_for`) VALUES
('aisle_contain', 'Hot and cold aisle containment', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Closes off the aisles so hot exhaust air never mixes with the cold air going in. The cooling here works 30% better.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 30, 'datacentre'),
('ap_pt', 'AP-PT access point', 'device', 'ap', 'AP', 'shelf,floor', 1, 1, '[{\"name\":\"Port0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'A standalone access point: cable it to a switch or router, and phones, tablets and IoT devices in the same room connect over Wi-Fi. Boosts the wireless devices using it.', 0, 3, 0, 'wireless', NULL, 15, 'ap', 0, 1, 0, 0, NULL, NULL, 'none', 15, 0, 0, 0, 0, 0, NULL),
('asa5505', 'ASA 5505 firewall', 'device', 'asa1u', 'ASA', 'shelf,rack', 1, 1, '[{\"name\":\"Eth0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Eth0/1\",\"kind\":\"copper\"},{\"name\":\"Eth0/2\",\"kind\":\"copper\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A small-office Cisco firewall with a built-in switch. Online, it blocks part of every breach.', 0, 3, 15, 'security', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 50, 0, 0, 0, 0, 0, NULL),
('blanking', 'Blanking panel', 'device', 'blank1u', 'BP', 'rack', 1, 2, '[]', NULL, 'Closes off an empty U so cold air goes through the servers instead of around them. Everything in its rack earns 1% more.', 0, 1, 0, 'misc', NULL, 0, 'none', 0, 1, 1, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('cable_mgmt', 'Cable management panel', 'device', 'cablemgmt1u', 'CM', 'rack', 1, 2, '[]', NULL, 'Keeps cables tidy and labelled, so faults are found fast and air flows. Everything in its rack earns 3% more.', 0, 1, 0, 'misc', NULL, 0, 'none', 0, 1, 3, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('cable_modem', 'Cable modem', 'device', 'modem', 'MDM', 'shelf,floor', 1, 1, '[{\"name\":\"WAN\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Eth0\",\"kind\":\"copper\"}]', NULL, 'Brings the internet in over the TV cable network, faster than DSL. Goes between the ISP box and your router. Boosts every device behind it a little.', 0, 3, 0, 'security', NULL, 12, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 10, 0, 0, 0, 0, 0, NULL),
('console', 'Console cable', 'cable', 'coil', NULL, NULL, 1, 1, NULL, 'console', 'Manage a device from a PC', 0, 3, 0, 'cable', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('copper', 'Copper cable', 'cable', 'coil', NULL, NULL, 1, 1, NULL, 'copper', 'Straight-through: unlike devices, e.g. laptop to router LAN', 0, 3, 0, 'cable', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('crac', 'CRAC unit', 'device', 'crac', 'CRAC', 'floor', 1, 1, '[]', NULL, 'Computer Room Air Conditioner: the big cabinet that keeps a datacentre cold. 25 kW of cooling for 4 kW.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 4000, 0, 25000, 0, 0, 0, NULL),
('crossover', 'Crossover cable', 'cable', 'coil', NULL, NULL, 1, 1, NULL, 'crossover', 'Like devices, e.g. laptop to laptop', 0, 3, 0, 'cable', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('datatech', 'DataTech', 'company', 'datatech', 'DT', NULL, 1, 1, NULL, NULL, 'Buy out DataTech and get your dad back. Needs every topic mastered. Buying it ends the game (you can go back afterwards).', 0, 3, 0, 'company', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('desk_fan', 'Desk fan', 'device', 'deskfan', 'FAN', 'floor,desk', 1, 1, '[]', NULL, 'Moves air over hot gear. Small, cheap and enough for a garage: 400 W of cooling for 40 W.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 40, 0, 400, 0, 0, 0, NULL),
('desk_kit', 'Office desk', 'furniture', 'desk', NULL, NULL, 3, 2, '[]', NULL, 'A desk with a spot beside it for a PC. Place it on open floor.', 0, 1, 0, 'furniture', 'desk', 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('dsl_modem', 'DSL modem', 'device', 'modem', 'MDM', 'shelf,floor', 1, 1, '[{\"name\":\"WAN\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Eth0\",\"kind\":\"copper\"}]', NULL, 'Brings the internet in over a telephone line. Goes between the ISP box and your router. Boosts every device behind it a little.', 0, 3, 0, 'security', NULL, 8, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 10, 0, 0, 0, 0, 0, NULL),
('fiber', 'Fiber cable', 'cable', 'coil', NULL, NULL, 1, 1, NULL, 'fiber', 'Long runs between racks', 0, 3, 0, 'cable', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('firewall', 'ASA 5506-X firewall', 'device', 'firewall', 'ASA', 'shelf,rack', 1, 1, '[{\"name\":\"WAN\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"LAN\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi0/0\",\"kind\":\"fiber\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Cisco ASA 5506-X: sits between the internet and your network. Online, it blocks part of every breach.', 0, 3, 25, 'security', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 50, 0, 0, 0, 0, 0, NULL),
('free_air', 'Free-air cooling', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Uses cold outside air instead of chillers when it can: the cooling here works 25% better and the bill drops 3 points.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 3, 0, 25, 'datacentre'),
('gen_diesel', 'Diesel generator', 'device', 'gendiesel', 'GEN', 'floor', 1, 1, '[]', NULL, 'A standby diesel generator: 25 kW more power. Datacentres keep these for when the grid fails.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 25000, 0, 0, 0, 0, NULL),
('gen_portable', 'Portable generator', 'device', 'genport', 'GEN', 'floor', 1, 1, '[]', NULL, 'A petrol generator: 3 kW more power for this place, so you can run more than the mains allows.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 3000, 0, 0, 0, 0, NULL),
('gen_turbine', 'Gas turbine generator', 'device', 'genturbine', 'GT', 'floor', 1, 1, '[]', NULL, 'An on-site gas turbine: 120 kW more power, enough for rows of GPU rigs.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 120000, 0, 0, 0, 0, NULL),
('gpu_card_budget', 'GPU card (budget)', 'part', 'gpucard', NULL, NULL, 1, 1, '[]', NULL, 'Install it in a server: +45% income.', 0, 1, 0, 'gpu', NULL, 45, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('gpu_card_pro', 'GPU card (pro)', 'part', 'gpucard', NULL, NULL, 1, 1, '[]', NULL, 'Install it in a server: +70% income.', 0, 1, 0, 'gpu', NULL, 70, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('gpu_card_std', 'GPU card', 'part', 'gpucard', NULL, NULL, 1, 1, '[]', NULL, 'Install it in a server: +60% income.', 0, 1, 0, 'gpu', NULL, 60, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('gpu_rig_budget', 'GPU rig (budget)', 'device', 'gpurig', 'GPU', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/0\",\"kind\":\"fiber\"}]', NULL, 'Rents out AI compute time. A cheaper build: 80% of the standard speed.', 48000, 3, 0, 'gpu', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 1200, 0, 0, 0, 0, 0, NULL),
('gpu_rig_pro', 'GPU rig (pro)', 'device', 'gpurig', 'GPU', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/0\",\"kind\":\"fiber\"}]', NULL, 'Rents out AI compute time. A premium build: 115% of the standard speed.', 69000, 3, 0, 'gpu', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 1800, 0, 0, 0, 0, 0, NULL),
('gpu_rig_std', 'GPU rig', 'device', 'gpurig', 'GPU', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/0\",\"kind\":\"fiber\"}]', NULL, 'Rents out AI compute time. Earns a lot once it is online.', 60000, 3, 0, 'gpu', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 1500, 0, 0, 0, 0, 0, NULL),
('home_router', 'Linksys WRT300N router', 'device', 'homerouter', 'WRT', 'shelf', 1, 1, '[{\"name\":\"WAN\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"LAN1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"LAN2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"LAN3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"LAN4\",\"kind\":\"copper\",\"role\":\"mdix\"}]', NULL, 'Cisco Linksys WRT300N wireless home router: 1x WAN, 4x LAN, Wi-Fi. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 25, 'ap', 0, 1, 0, 0, NULL, NULL, 'none', 15, 0, 0, 0, 0, 0, NULL),
('hwic_ap', 'HWIC-AP-AG-B wireless module', 'part', 'module', 'HWIC', NULL, 1, 1, NULL, NULL, 'Turns an ISR router into a Wi-Fi access point for phones, tablets and IoT in the same room.', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'r1841,r2811,r1941,r2901,r2911', '[]', 'ap', 0, 0, 0, 0, 0, 0, NULL),
('inrow_cooler', 'In-row cooler', 'device', 'inrow', 'IRC', 'floor', 1, 1, '[]', NULL, 'Sits in the row between racks and cools the air right where the servers blow it out: 8 kW of cooling for 1.2 kW.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 1200, 0, 8000, 0, 0, 0, NULL),
('insulation', 'Better insulation', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Keeps the heat outside out. The cooling here works 15% better.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 15, 'garage,office'),
('iot_camera', 'IP camera', 'device', 'iot_camera', 'CAM', 'floor', 1, 1, '[]', NULL, 'A security camera that streams over the network. Online, it helps catch attacks: it blocks part of every breach. Connects over Wi-Fi.', 0, 3, 5, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('iot_env', 'Environment sensor', 'device', 'iot_sensor', 'ENV', 'floor', 1, 1, '[]', NULL, 'Measures temperature, humidity and air quality for a smart city. Connects over Wi-Fi.', 450, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('iot_light', 'Smart light', 'device', 'iot_light', 'LGT', 'floor', 1, 1, '[]', NULL, 'An IoT bulb you can switch from the network. Connects over Wi-Fi.', 4, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('iot_parking', 'Parking sensor', 'device', 'iot_sensor', 'PRK', 'floor', 1, 1, '[]', NULL, 'Tells drivers which parking spaces are free. Connects over Wi-Fi.', 500, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('iot_plc', 'Industrial controller (PLC)', 'device', 'iot_plc', 'PLC', 'floor', 1, 1, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Runs machines in a factory. Industrial devices are wired for reliability: cable it to a switch.', 14000, 3, 0, 'iot', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 60, 0, 0, 0, 0, 0, NULL),
('iot_plug', 'Smart plug', 'device', 'iot_plug', 'PLG', 'floor', 1, 1, '[]', NULL, 'Switches whatever is plugged into it on and off over the network. Connects over Wi-Fi.', 10, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('iot_street', 'Smart street light', 'device', 'iot_street', 'STL', 'floor', 1, 1, '[]', NULL, 'Dims and brightens itself as people pass, run from the network. Connects over Wi-Fi.', 3500, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 100, 0, 0, 0, 0, 0, NULL),
('iot_thermo', 'Smart thermostat', 'device', 'iot_thermo', 'THR', 'floor', 1, 1, '[]', NULL, 'Reads the temperature and controls heating and cooling over the network. Connects over Wi-Fi.', 40, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('iot_traffic', 'Traffic light controller', 'device', 'iot_traffic', 'TRF', 'floor', 1, 1, '[]', NULL, 'Times a junction’s lights from the network to keep traffic moving. Connects over Wi-Fi.', 5500, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 150, 0, 0, 0, 0, 0, NULL),
('iot_waste', 'Waste sensor', 'device', 'iot_sensor', 'WST', 'floor', 1, 1, '[]', NULL, 'A smart-city sensor that reports when bins are full. Councils pay for the data. Connects over Wi-Fi.', 380, 3, 0, 'iot', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 6, 0, 0, 0, 0, 0, NULL),
('ip_phone', 'IP phone (VoIP)', 'device', 'ipphone', 'IPP', 'desk,floor', 1, 1, '[{\"name\":\"Switch\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"PC\",\"kind\":\"copper\"}]', NULL, 'A phone that makes calls over the network (Voice over IP). It has a second port so a PC can plug in through it. Switches with PoE can power it through the cable.', 150, 3, 0, 'end', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 8, 0, 0, 0, 0, 0, NULL),
('isp_box', 'ISP fibre box', 'device', 'ispbox', 'ISP', NULL, 1, 1, '[{\"name\":\"LAN\",\"kind\":\"copper\",\"role\":\"mdix\"}]', NULL, 'Where the internet comes in', 0, 1, 0, 'network', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('isp_fiber', 'ISP fibre panel', 'device', 'fibrepanel', 'ISP', NULL, 1, 1, '[{\"name\":\"LAN\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi0/0\",\"kind\":\"fiber\"}]', NULL, 'The datacentre’s connection to the internet: copper and fibre.', 0, 1, 0, 'network', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('kvm', 'KVM switch', 'device', 'kvm1u', 'KVM', 'rack', 1, 2, '[]', NULL, 'Keyboard, Video, Mouse: one console to manage every server in the rack. Everything in its rack earns 5% more.', 0, 1, 0, 'misc', NULL, 0, 'none', 0, 1, 5, 0, NULL, NULL, 'none', 30, 0, 0, 0, 0, 0, NULL),
('laptop', 'Laptop', 'device', 'laptop', 'Laptop', 'bench,desk', 1, 1, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"USB0\",\"kind\":\"console\"}]', NULL, 'A cheap laptop. 1x Eth0. Goes on a workbench or a desk.', 20, 3, 0, 'end', NULL, 0, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 60, 0, 0, 0, 0, 0, NULL),
('lap_pt', 'LAP-PT lightweight AP', 'device', 'ap', 'LAP', 'floor', 1, 1, '[{\"name\":\"Gi0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'A lightweight access point does nothing on its own: it needs a Wireless LAN Controller online in the same building to tell it what to do. Boosts the wireless devices using it.', 0, 3, 0, 'wireless', NULL, 30, 'lap', 0, 1, 0, 0, NULL, NULL, 'none', 15, 0, 0, 0, 0, 0, NULL),
('led_lighting', 'LED lighting', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Swaps the old lights for LEDs. Cuts this place\'s electricity bill by 2 points.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 2, 0, 0, NULL),
('load_balancer', 'Load balancer', 'device', 'lb1u', 'LB', 'rack', 1, 2, '[{\"name\":\"Gi0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi0/2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi0/3\",\"kind\":\"copper\",\"role\":\"mdix\"}]', NULL, 'Shares incoming traffic between several servers, so none is overloaded and one can fail safely. Servers behind it earn 20% more.', 0, 3, 0, 'misc', NULL, 20, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 200, 0, 0, 0, 0, 0, NULL),
('nas', 'NAS storage', 'device', 'nas2u', 'NAS', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Network Attached Storage: a box of drives that shares files over the network. Clients rent the space.', 9000, 3, 0, 'misc', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 300, 0, 0, 0, 0, 0, NULL),
('net_ctrl', 'Network Controller', 'device', 'ctl1u', 'NC', 'rack', 1, 1, '[{\"name\":\"Gi0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Centralised management: one controller configures and monitors the whole network, so everything runs better. Online, every end device in the building earns 10% more.', 0, 3, 0, 'security', NULL, 0, 'none', 10, 1, 0, 0, NULL, NULL, 'none', 120, 0, 0, 0, 0, 0, NULL),
('nm_1cfe', 'NM-1CFE module', 'part', 'module', 'NM', NULL, 1, 1, NULL, NULL, 'Network module with one copper FastEthernet port (Fa{bay}/0).', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'pt_router,r2620xm,r2621xm', '[{\"name\":\"Fa{b}/0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', 'none', 0, 0, 0, 0, 0, 0, NULL),
('nm_1cge', 'NM-1CGE module', 'part', 'module', 'NM', NULL, 1, 1, NULL, NULL, 'Network module with one copper Gigabit Ethernet port.', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'pt_router', '[{\"name\":\"Gi{b}/0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', 'none', 0, 0, 0, 0, 0, 0, NULL),
('nm_1ffe', 'NM-1FFE module', 'part', 'module', 'NM', NULL, 1, 1, NULL, NULL, 'Network module with one fibre FastEthernet port.', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'pt_router,r2620xm,r2621xm', '[{\"name\":\"Fa{b}/0\",\"kind\":\"fiber\"}]', 'none', 0, 0, 0, 0, 0, 0, NULL),
('nm_1fge', 'NM-1FGE module', 'part', 'module', 'NM', NULL, 1, 1, NULL, NULL, 'Network module with one fibre Gigabit Ethernet port.', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'pt_router', '[{\"name\":\"Gi{b}/0\",\"kind\":\"fiber\"}]', 'none', 0, 0, 0, 0, 0, 0, NULL),
('patch_panel', 'Patch panel', 'device', 'patch1u', 'PP', 'rack', 1, 2, '[{\"name\":\"P1\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P2\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P3\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P4\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P5\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P6\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P7\",\"kind\":\"copper\",\"role\":\"pass\"},{\"name\":\"P8\",\"kind\":\"copper\",\"role\":\"pass\"}]', NULL, 'Where the building\'s cable runs end, so devices are patched in with short cables instead of long ones. Passive: any copper cable plugs in, and links pass straight through.', 0, 1, 0, 'misc', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('pc', 'Desktop PC', 'device', 'tower', 'PC', 'desk,bench', 1, 1, '[{\"name\":\"Fa0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, '1x Fa0, 100 Mb/s. Earns only with someone at it: hire an earner in the office or datacentre. In the garage you work one yourself.', 120, 3, 0, 'end', NULL, 0, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 250, 0, 0, 0, 0, 0, NULL),
('pdu', 'Rack PDU', 'device', 'pdu1u', 'PDU', 'rack', 1, 2, '[]', NULL, 'Power Distribution Unit: feeds power to everything in its rack. A rack needs one before any of its gear runs.', 0, 1, 0, 'misc', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('plat_psu', '80 PLUS Platinum power supplies', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Power supplies that waste less as heat: the gear here runs 15% cooler and the bill drops 2 points.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 2, 15, 0, 'office,datacentre'),
('portable_ac', 'Portable air conditioner', 'device', 'portac', 'AC', 'floor', 1, 1, '[]', NULL, 'A room air conditioner on wheels: 2.5 kW of cooling. It draws 900 W itself, so watch your power.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 900, 0, 2500, 0, 0, 0, NULL),
('printer', 'Network printer', 'device', 'printer', 'PRN', 'floor,desk', 1, 1, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'A printer on the network that everyone can share. Cable it to a switch.', 15, 3, 0, 'end', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 50, 0, 0, 0, 0, 0, NULL),
('pt_hub', 'PT-Hub', 'device', 'hub', 'HUB', 'shelf,desk,floor', 1, 1, '[{\"name\":\"Port1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Port2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Port3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Port4\",\"kind\":\"copper\",\"role\":\"mdix\"}]', NULL, 'A hub repeats every frame out of every port, so all devices share the bandwidth and collide. Cheap, but a switch is far better. Boosts every device behind it a little.', 0, 3, 0, 'network', NULL, 10, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 15, 0, 0, 0, 0, 0, NULL),
('pt_router', 'PT-Router', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Fa1/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Packet Tracer’s generic router: an empty chassis you can fill with interface modules. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 38, 'none', 0, 1, 0, 2, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('pt_switch', 'PT-Switch', 'device', 'switch1u', 'SW', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/4\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/5\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/6\",\"kind\":\"copper\",\"role\":\"mdix\"}]', NULL, 'Packet Tracer’s generic switch: it learns MAC addresses and only sends each frame where it needs to go. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 25, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 60, 0, 0, 0, 0, 0, NULL),
('r1841', 'Cisco 1841 router', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A classic branch router from CCNA labs: 2x FastEthernet. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 32, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r1941', 'Cisco 1941 ISR', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Gi0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Second-generation ISR with 2x Gigabit Ethernet. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 50, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r2620xm', 'Cisco 2620XM router', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'An older modular router: one FastEthernet port and a console port. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 25, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r2621xm', 'Cisco 2621XM router', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Like the 2620XM with a second FastEthernet port, so it can route between two networks. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 28, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r2811', 'Cisco 2811 router', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'An Integrated Services Router that can do NAT and DHCP for a small office. Fitted with a wireless card here, so it is also a Wi-Fi access point. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 45, 'ap', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r2901', 'Cisco 2901 ISR', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Gi0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A branch-office ISR with 2x Gigabit and module bays. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 55, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r2911', 'Cisco 2911 ISR', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Gi0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/2\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'The 2901’s bigger sibling: 3x Gigabit, so one router can join three networks. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 58, 'none', 0, 1, 0, 1, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r4321', 'Cisco ISR 4321', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Gi0/0/0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi0/0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A compact fourth-generation ISR. Interfaces are numbered slot/subslot/port, like Gi0/0/0. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 55, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('r8200', 'Catalyst 8200 edge router', 'device', 'router1u', 'R', 'rack', 1, 1, '[{\"name\":\"Gi0/0/0\",\"kind\":\"fiber\"},{\"name\":\"Gi0/0/1\",\"kind\":\"fiber\"},{\"name\":\"Gi0/0/2\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A modern edge router for a datacentre’s connection to the world: fibre uplinks and SD-WAN. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 80, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 150, 0, 0, 0, 0, 0, NULL),
('router', 'ISR 4331 router', 'device', 'router1u', 'R', 'shelf,rack', 1, 1, '[{\"name\":\"Gi0/0\",\"kind\":\"fiber\"},{\"name\":\"Gi0/1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Cisco ISR 4331 Integrated Services Router: 2x Gigabit, routes between networks. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 60, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 80, 0, 0, 0, 0, 0, NULL),
('san', 'SAN storage array', 'device', 'san3u', 'SAN', 'rack', 1, 2, '[{\"name\":\"Fc0\",\"kind\":\"fiber\"},{\"name\":\"Fc1\",\"kind\":\"fiber\"}]', NULL, 'Storage Area Network: high-speed block storage on its own fibre network, for databases and virtual machines.', 40000, 3, 0, 'misc', NULL, 0, 'none', 0, 3, 0, 0, NULL, NULL, 'none', 800, 0, 0, 0, 0, 0, NULL),
('server', 'Web server (UCS C220)', 'device', 'rack2u', 'SRV', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Eth1\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Cisco UCS C220 rack server running a website (HTTP and HTTPS).', 25000, 3, 0, 'end', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 450, 0, 0, 0, 0, 0, NULL),
('server_rack', 'Server rack', 'furniture', 'rack', NULL, NULL, 1, 2, '[]', NULL, 'An empty 12U rack cabinet. Place it on open floor, then mount gear in it: a PDU first, so it has power.', 0, 1, 0, 'furniture', 'rack', 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 0, 0, 0, NULL),
('smartphone', 'Smartphone', 'device', 'phone', 'PH', 'floor,desk', 1, 1, '[]', NULL, 'Connects over Wi-Fi: it needs an access point or a wireless router in the same room. Earns once it is online.', 12, 3, 0, 'end', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 5, 0, 0, 0, 0, 0, NULL),
('smart_strips', 'Smart power strips', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Switch off what isn\'t in use. Cuts this place\'s electricity bill by 2 points.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 2, 0, 0, 'garage,office'),
('smart_tv', 'Smart TV', 'device', 'tv', 'TV', 'floor', 1, 1, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Streams from the network. Cable it to a switch.', 60, 3, 0, 'end', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 120, 0, 0, 0, 0, 0, NULL),
('solar_roof', 'Rooftop solar panels', 'upgrade', 'upgrade', NULL, NULL, 1, 1, NULL, NULL, 'Makes some of your own electricity. Cuts this place\'s bill by 4 points.', 0, 1, 0, 'power', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 0, 0, 0, 4, 0, 0, 'garage,office'),
('srv_db', 'Database server', 'device', 'rack2u', 'DB', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Eth1\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Runs the databases behind websites and apps. Two network ports for redundancy.', 32000, 3, 0, 'end', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 550, 0, 0, 0, 0, 0, NULL),
('srv_dhcp', 'DHCP server', 'device', 'rack2u', 'DHCP', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Hands out IP addresses, gateways and DNS settings to every device that joins the network.', 18000, 3, 0, 'end', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 450, 0, 0, 0, 0, 0, NULL),
('srv_dns', 'DNS server', 'device', 'rack2u', 'DNS', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Turns names like netforge.local into IP addresses, so nobody has to remember numbers.', 20000, 3, 0, 'end', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 450, 0, 0, 0, 0, 0, NULL),
('srv_email', 'Email server', 'device', 'rack2u', 'MAIL', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Sends and stores email for your clients using SMTP and POP3.', 22000, 3, 0, 'end', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 450, 0, 0, 0, 0, 0, NULL),
('srv_file', 'File server', 'device', 'rack2u', 'FILE', 'rack', 1, 2, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"}]', NULL, 'Stores shared files and serves them with FTP, so a whole team works from one place.', 26000, 3, 0, 'end', NULL, 0, 'none', 0, 2, 0, 0, NULL, NULL, 'none', 450, 0, 0, 0, 0, 0, NULL),
('sw2950', 'Catalyst 2950 switch', 'device', 'switch1u', 'SW', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/4\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/5\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/6\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/7\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/8\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A legacy Layer 2 Catalyst: FastEthernet only, no Gigabit uplink. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 30, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 60, 0, 0, 0, 0, 0, NULL),
('sw3560', 'Catalyst 3560-24PS switch', 'device', 'switch1u', 'SW', 'rack', 1, 1, '[{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/4\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/5\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/6\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/7\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/8\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi0/1\",\"kind\":\"fiber\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A Layer 3 switch: it can route between VLANs itself. PS means Power over Ethernet, so it can power IP phones and access points through the cable. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 55, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 300, 0, 0, 0, 0, 0, NULL),
('sw3650', 'Catalyst 3650 switch', 'device', 'switch1u', 'SW', 'rack', 1, 1, '[{\"name\":\"Gi1/0/1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/4\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/5\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/6\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/7\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/0/8\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi1/1/1\",\"kind\":\"fiber\"},{\"name\":\"Gi1/1/2\",\"kind\":\"fiber\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'A Layer 3 Gigabit switch for the core of a network, with fibre uplinks. Boosts every device behind it.', 0, 3, 0, 'network', NULL, 65, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 350, 0, 0, 0, 0, 0, NULL),
('switch8', 'Catalyst 2960 switch', 'device', 'switch1u', 'SW', 'shelf,rack', 1, 1, '[{\"name\":\"Fa0/1\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/2\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/3\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/4\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/5\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/6\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/7\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Fa0/8\",\"kind\":\"copper\",\"role\":\"mdix\"},{\"name\":\"Gi0/1\",\"kind\":\"fiber\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Cisco Catalyst 2960, the switch in most CCNA labs: 8x FastEthernet, 1x Gigabit uplink. Boosts every device behind it. Goes on a shelf or in a rack.', 0, 3, 0, 'network', NULL, 40, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 60, 0, 0, 0, 0, 0, NULL),
('tablet', 'Tablet', 'device', 'tablet', 'TAB', 'floor,desk', 1, 1, '[]', NULL, 'A wireless-only device like the smartphone, with a bigger screen. Needs Wi-Fi in the same room.', 30, 3, 0, 'end', NULL, 0, 'client', 0, 1, 0, 0, NULL, NULL, 'none', 10, 0, 0, 0, 0, 0, NULL),
('ups', 'UPS (3U)', 'device', 'ups3u', 'UPS', 'rack', 1, 2, '[]', NULL, 'Uninterruptible Power Supply: batteries that keep the rack running through power cuts. Each one in a powered rack lets your network keep earning 2 hours longer while you are away (up to 8 hours more).', 0, 1, 0, 'misc', NULL, 0, 'none', 0, 3, 0, 0, NULL, NULL, 'none', 50, 0, 0, 0, 0, 0, NULL),
('wlc_pt', 'Wireless LAN Controller', 'device', 'wlc1u', 'WLC', 'rack', 1, 1, '[{\"name\":\"Gi1\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Gi2\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Con0\",\"kind\":\"console\"}]', NULL, 'Manages every lightweight access point (LAP) in the building from one place: settings, channels and security.', 0, 3, 0, 'wireless', NULL, 0, 'wlc', 0, 1, 0, 0, NULL, NULL, 'none', 100, 0, 0, 0, 0, 0, NULL),
('wmp300n', 'WMP300N wireless card', 'part', 'wificard', 'WMP', NULL, 1, 1, NULL, NULL, 'A Linksys PCI Wi-Fi card for a desktop PC, so it can go online over Wi-Fi without a cable.', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'pc', '[]', 'client', 0, 0, 0, 0, 0, 0, NULL),
('work_laptop', 'Work laptop', 'device', 'worklaptop', 'WL', 'bench,desk,floor', 1, 1, '[{\"name\":\"Eth0\",\"kind\":\"copper\",\"role\":\"mdi\"},{\"name\":\"Console\",\"kind\":\"console\"}]', NULL, 'Your admin laptop. Run a console cable from it to a router\'s or switch\'s console port, then open a terminal to configure the device. It earns nothing itself.', 0, 1, 0, 'end', NULL, 0, 'none', 0, 1, 0, 0, NULL, NULL, 'none', 60, 0, 0, 0, 0, 0, NULL),
('wpc300n', 'WPC300N wireless card', 'part', 'wificard', 'WPC', NULL, 1, 1, NULL, NULL, 'A Linksys PC-card Wi-Fi adapter for a laptop, so it can go online over Wi-Fi without a cable.', 0, 1, 0, 'modules', NULL, 0, 'none', 0, 1, 0, 0, 'laptop', '[]', 'client', 0, 0, 0, 0, 0, 0, NULL);

-- --------------------------------------------------------

--
-- Table structure for table `levels`
--

CREATE TABLE `levels` (
  `id` int(10) UNSIGNED NOT NULL,
  `world_id` int(10) UNSIGNED NOT NULL,
  `sort_order` smallint(6) NOT NULL,
  `title` varchar(80) NOT NULL,
  `lesson` text NOT NULL,
  `questions_per_run` tinyint(3) UNSIGNED NOT NULL DEFAULT 5,
  `pass_pct` tinyint(3) UNSIGNED NOT NULL DEFAULT 60,
  `archived` tinyint(1) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `levels`
--

INSERT INTO `levels` (`id`, `world_id`, `sort_order`, `title`, `lesson`, `questions_per_run`, `pass_pct`, `archived`) VALUES
(1, 1, 1, 'Networks and their parts', 'A **network** is two or more devices connected so they can share resources. Every network is built from three kinds of parts:\n\n- **End devices** (hosts) are where data starts or ends: laptops, phones, servers and printers.\n- **Intermediary devices** connect end devices and move data between them: switches, routers, wireless access points and firewalls.\n- **Network media** is the path the data travels over: copper cable, fibre-optic cable or wireless.\n\nA host that offers a service is a **server**, and a host that asks for one is a **client**. One computer can be both.\n\nIn a **peer-to-peer** network, devices share directly with no dedicated server. It’s cheap and simple, but hard to scale and secure.', 5, 60, 0),
(2, 1, 2, 'LANs, WANs and the internet', 'A **LAN** (local area network) covers a small area such as a home, school or office, and is run by one person or organisation. A **WAN** (wide area network) links LANs over long distances and is usually run by service providers.\n\nThe **internet** is a worldwide collection of interconnected networks. An **intranet** is a private network for an organisation’s own members, and an **extranet** gives outsiders such as suppliers secure access to parts of it.\n\nHomes reach the internet through an **ISP** (internet service provider) over cable, DSL, fibre, cellular or satellite.\n\nA reliable network has four qualities:\n\n- **Fault tolerance**: redundant paths, so one failure doesn’t cut everyone off.\n- **Scalability**: it can grow without slowing existing users.\n- **Quality of service (QoS)**: time-sensitive traffic such as voice gets priority.\n- **Security**: confidentiality, integrity and availability of data.', 5, 60, 0),
(3, 1, 3, 'Talking to a Cisco device', 'Cisco switches and routers run **IOS**. You reach its command line through the **console port** with a console cable, which works even before the device has any network settings, or remotely with **SSH** (encrypted). Telnet also works remotely but sends everything in plain text, so avoid it.\n\nIOS has command modes, each with its own prompt:\n\n- **User EXEC** `Switch>`: basic monitoring only.\n- **Privileged EXEC** `Switch#`: every show command. Enter it with `enable`.\n- **Global configuration** `Switch(config)#`: change settings. Enter it with `configure terminal`.\n- **Interface configuration** `Switch(config-if)#`: settings for one port.\n\nBasic setup: name the device with `hostname`, protect privileged EXEC with `enable secret`, then save with `copy running-config startup-config` so the settings survive a reboot.', 5, 60, 0),
(4, 1, 7, 'Binary Blitz', 'Computers store everything as **bits**, each a 0 or a 1. An IPv4 address is 32 bits, written as four 8-bit **octets** in decimal, like `192.168.1.10`.\n\nEach bit in an octet has a place value:\n\n- `128 64 32 16 8 4 2 1`\n\n**Binary to decimal:** add the place values where there’s a 1. `10100000` = 128 + 32 = **160**.\n\n**Decimal to binary:** go left to right. If the number is at least the place value, write 1 and subtract it; otherwise write 0. For 200: 128 (72 left), 64 (8 left), 0, 0, 8 (0 left), 0, 0, 0, giving `11001000`.\n\nIn Binary Blitz you have **20 seconds** per question. Speed comes with practice.', 6, 60, 0),
(5, 1, 9, 'Subnet calculator', 'An IPv4 address has a **network** part and a **host** part. The **prefix length**, like `/24`, says how many of the 32 bits are the network part. The **subnet mask** says the same thing in dotted decimal: `/24` is `255.255.255.0`.\n\nWith a `/n` prefix there are 32 − n host bits, so 2^(32 − n) addresses. Two are reserved:\n\n- the **network address**: all host bits 0\n- the **broadcast address**: all host bits 1\n\nSo **usable hosts = 2^(32 − n) − 2**.\n\nExample: `192.168.10.77/26`. The mask is `255.255.255.192`, so blocks are 64 addresses wide: .0, .64, .128, .192. Since 77 falls in the .64 block, the network is `192.168.10.64`, the broadcast is `192.168.10.127`, and hosts .65 to .126 are usable (62 hosts).\n\nEvery question here is generated fresh, so you can practise as much as you like.', 6, 60, 0),
(6, 1, 4, 'The OSI model', 'Networks are easier to understand in **layers**. Each layer does one job and only talks to the layers directly above and below it.\n\nThe **OSI model** has seven layers. From the bottom:\n\n1. **Physical**: bits on the wire, light or radio.\n2. **Data link**: frames between devices on the same network, using **MAC addresses**. Switches work here.\n3. **Network**: packets between networks, using **IP addresses**. Routers work here.\n4. **Transport**: segments between applications, using **port numbers** (TCP and UDP).\n5. **Session**, 6. **Presentation**, 7. **Application**: what the user\'s program sees.\n\nThe **TCP/IP model** is the one the internet actually uses. It folds those seven into four: Network access (OSI 1 and 2), Internet (3), Transport (4) and Application (5 to 7).\n\nAs data goes down the stack, each layer wraps it in its own header. This is **encapsulation**, and the result has a different name at each layer, its **PDU**: a **segment** at Transport, a **packet** at Network, a **frame** at Data link, and **bits** at Physical. The receiver unwraps it on the way back up.', 4, 70, 0),
(7, 1, 5, 'Ethernet, MAC and ARP', 'Inside a LAN, devices find each other with **MAC addresses**: 48-bit hardware addresses written as 12 hex digits, like `00:1A:2B:3C:4D:5E`. Every Ethernet **frame** carries a destination MAC, a source MAC, an EtherType saying what\'s inside (usually IPv4 or IPv6), the data, and an **FCS** check at the end.\n\nA **switch** learns which MAC lives on which port by reading the source address of every frame, and keeps a MAC address table. When it knows the destination it forwards the frame out of that one port. When it doesn\'t, it **floods** the frame out of every port except the one it came in on.\n\nHosts know IP addresses, not MACs. **ARP** fills the gap for IPv4:\n\n- The host broadcasts \"who has 192.168.1.1?\"\n- The owner replies by unicast with its MAC.\n- The host caches the answer in its ARP table.\n\nFor a destination on another network, the host ARPs for its **default gateway**, not the far host.', 5, 70, 0),
(8, 1, 6, 'Cables and interfaces', 'Copper Ethernet ports come in two styles. Hosts and routers transmit on one pair of wires (**MDI**); switches transmit on the other (**MDI-X**).\n\n- **Straight-through** cable joins unlike devices: PC to switch, router to switch.\n- **Crossover** cable joins like devices: switch to switch, PC to PC, router to router.\n- Most modern ports have **Auto-MDIX** and fix this themselves, but the CCNA (and NetForge) still expects the right cable.\n\nTwisted pair runs up to **100 metres**. Cat5e carries 1 Gbps, Cat6a 10 Gbps. **Fibre** carries light: **multimode** for shorter runs inside a building, **single-mode** for long distances. A **console** (rollover) cable is for managing a device, not for data.\n\n`show interfaces` tells you how a port is doing:\n\n- **up / up**: working.\n- **down / down**: no physical link, so check the cable.\n- **up / down**: the cable is fine, but Layer 2 isn\'t (for example, mismatched settings).\n- **administratively down**: someone typed `shutdown`.\n\nA **duplex mismatch** (one side full, the other half) still links up but runs slowly, with late collisions on the half-duplex side.', 5, 70, 0),
(9, 1, 8, 'IPv4 addressing', 'An IPv4 address is 32 bits. The **prefix** (like `/24`) says how many of those bits name the network; the rest name the host.\n\nSome ranges are special:\n\n- **Private** addresses work only inside a network and need NAT to reach the internet: `10.0.0.0/8`, `172.16.0.0/12` (172.16 to 172.31) and `192.168.0.0/16`.\n- **Loopback** `127.0.0.1` is the host talking to itself.\n- **Link-local** `169.254.x.x` (APIPA) is what a host gives itself when no DHCP server answers.\n- **Multicast** is `224.0.0.0/4`, and `255.255.255.255` is a broadcast to everyone on the local network.\n\nA host only talks directly to addresses in its own subnet. For everything else it sends packets to its **default gateway**, which must be in the **same subnet** as the host.', 4, 70, 0),
(10, 1, 10, 'IPv6 addressing', 'IPv6 addresses are **128 bits**, written as eight groups of four hex digits. Two rules shorten them:\n\n- Drop leading zeros in a group: `0db8` becomes `db8`.\n- Replace one run of all-zero groups with `::`, once per address.\n\nSo `2001:0db8:0000:0000:0000:0000:0000:0001` becomes `2001:db8::1`.\n\nAddress types you\'ll see:\n\n- **Global unicast** `2000::/3`: public, routable on the internet.\n- **Link-local** `FE80::/10`: every IPv6 interface has one; it never leaves the link.\n- **Unique local** `FC00::/7`: private, like IPv4\'s 10.x.\n- **Multicast** `FF00::/8`. IPv6 has no broadcast at all.\n\nIPv6 has no ARP either. **NDP** (Neighbor Discovery, part of ICMPv6) finds neighbours\' MAC addresses and routers. With **SLAAC**, a host takes the network **prefix** from a router\'s Router Advertisement and makes up its own interface ID, often with EUI-64.', 5, 70, 0),
(11, 1, 11, 'Wireless, virtualisation and the cloud', '**Wireless LANs** (Wi-Fi, IEEE 802.11) use radio in the 2.4 GHz, 5 GHz and 6 GHz bands. The network\'s name is its **SSID**. In 2.4 GHz only channels **1, 6 and 11** don\'t overlap, so neighbouring access points should use those.\n\n**Virtualisation** runs many virtual machines on one physical server:\n\n- A **type 1 hypervisor** runs directly on the hardware (bare metal). It\'s what datacentres use.\n- A **type 2 hypervisor** runs as an app on a normal operating system, like a lab VM on your laptop.\n- **Containers** share the host\'s OS kernel instead of each carrying a full operating system, so they start faster and use less memory.\n\n**Cloud** services come in three main models:\n\n- **SaaS**: you use finished software, like webmail.\n- **PaaS**: you deploy your own code on the provider\'s platform.\n- **IaaS**: you rent virtual servers, storage and networks and manage them yourself.', 5, 70, 0),
(12, 2, 1, 'VLANs and trunking', 'A **VLAN** splits one switch into separate virtual LANs. Each VLAN is its own **broadcast domain**, so staff, guests and servers can share hardware but stay apart.\n\n- An **access port** belongs to one VLAN and connects an end device.\n- A **trunk** carries many VLANs between switches (or to a router) by adding an **802.1Q** tag: 4 bytes holding a 12-bit VLAN ID, so VLANs 1 to 4094.\n- Frames in the **native VLAN** (VLAN 1 by default) cross a trunk untagged.\n\n```\ninterface g0/2\n switchport mode access\n switchport access vlan 10\n```\n\nHosts in different VLANs need a **Layer 3 device** to talk: a router with one subinterface per VLAN (**router-on-a-stick**), or a Layer 3 switch with SVIs.\n\n```\ninterface g0/0.10\n encapsulation dot1Q 10\n ip address 192.168.10.1 255.255.255.0\n```', 5, 70, 0),
(13, 2, 2, 'Spanning Tree and EtherChannel', 'Extra links between switches give redundancy, but Ethernet frames have no TTL, so a loop would circle forever in a **broadcast storm**. **Spanning Tree (STP, 802.1D; Rapid STP, 802.1w)** blocks just enough ports to break every loop.\n\n1. The switch with the lowest **bridge ID** (priority, default **32768**, then MAC address) becomes the **root bridge**.\n2. Every other switch picks a **root port**: its best path to the root.\n3. Each link gets one **designated port** that forwards.\n4. Anything left becomes an **alternate** (blocked) port, ready if a link fails.\n\n**PortFast** lets access ports for end devices skip straight to forwarding. **BPDU Guard** error-disables a PortFast port if a switch is plugged into it.\n\n**EtherChannel** bundles several physical links into one logical link, so STP sees one link and doesn\'t block any of them. Negotiate it with **LACP** (open standard) or **PAgP** (Cisco), or force it with mode **on**.', 5, 70, 0),
(14, 2, 3, 'Wireless LANs', 'Small sites use **autonomous** access points: each one is set up separately, like a home router.\n\nBigger sites use **lightweight APs** run by a **Wireless LAN Controller (WLC)**. The WLC holds the configuration, picks channels and power, and handles roaming. Each AP builds a **CAPWAP** tunnel to the controller and sends its control messages through it.\n\nAP modes include:\n\n- **Local**: serves clients and tunnels their traffic to the WLC. Connect it to an **access port**.\n- **FlexConnect**: switches client traffic locally at a branch, and keeps working if the WLC link fails. Connect it to a trunk.\n- **Monitor**: only listens, to spot rogue APs and attacks.\n- **Sniffer**: captures wireless traffic for analysis.\n\nA WLC\'s own ports usually connect to a switch as a trunk, often bundled as a **LAG**.', 5, 70, 0),
(15, 2, 4, 'Port security and access control', '**Port security** limits which MAC addresses may use a switch port:\n\n```\ninterface g0/5\n switchport mode access\n switchport port-security\n switchport port-security maximum 2\n switchport port-security mac-address sticky\n```\n\n**Sticky** learns the first MACs it sees and saves them in the running config. When an unknown MAC shows up, the **violation mode** decides what happens:\n\n- **Protect**: drop its frames silently.\n- **Restrict**: drop them, log it and count the violation.\n- **Shutdown** (the default): put the port in **err-disabled** state.\n\nTo recover an err-disabled port, fix the cause, then enter `shutdown` and `no shutdown` on it (or set up `errdisable recovery`).\n\n**802.1X** goes further: a device must authenticate, usually against a RADIUS server, before the port passes any of its traffic.', 5, 70, 0),
(16, 2, 5, 'Routing tables and administrative distance', 'A router forwards each packet by looking up its destination in the **routing table** (`show ip route`). Each entry starts with a code:\n\n- **C** connected network, **L** the router\'s own address on it (/32)\n- **S** static, **O** OSPF, **D** EIGRP, **R** RIP\n- `*` marks a candidate default route\n\nWhen several entries match, the **longest prefix** wins: for 10.1.1.5, a /24 beats a /16, which beats a /8.\n\nWhen two sources offer the same prefix, the router trusts the lowest **administrative distance (AD)**:\n\n- Connected 0, static 1, EIGRP 90, OSPF 110, RIP 120.\n\n**Metric** is different: it only compares routes from the same protocol (OSPF cost, RIP hop count).\n\nThe **gateway of last resort** is the default route, used when nothing else matches.', 5, 70, 0),
(17, 2, 6, 'Static and default routes', 'A **static route** is one you type in:\n\n```\nip route 192.168.2.0 255.255.255.0 10.0.0.2\n```\n\nThat says \"reach 192.168.2.0/24 through the **next hop** 10.0.0.2\". A static route can also name an exit interface, or both.\n\n- A **default route** matches everything: `ip route 0.0.0.0 0.0.0.0 203.0.113.1`. In IPv6 it\'s `ipv6 route ::/0 2001:db8::1`.\n- A **host route** points at a single address: a /32 in IPv4, a /128 in IPv6.\n- A **floating static route** has a higher AD than the main route, like `ip route 0.0.0.0 0.0.0.0 198.51.100.1 5`. It only goes into the table when the main route disappears.\n\nIPv6 routing is off by default on Cisco routers: turn it on with `ipv6 unicast-routing`.\n\nStatic routes are simple and predictable, but they don\'t adapt: if the network changes, someone has to edit them by hand.', 5, 70, 0),
(18, 2, 7, 'OSPF', '**OSPF** is a **link-state** routing protocol. Every router learns the full map of its area and works out the best paths itself. Its metric is **cost**, based on interface bandwidth. In single-area OSPF every interface sits in the backbone, **area 0**.\n\n```\nrouter ospf 1\n router-id 1.1.1.1\n network 10.1.1.0 0.0.0.255 area 0\n```\n\nThe **router ID** comes from the `router-id` command, or else the highest loopback address, or else the highest active interface address.\n\nRouters become **neighbours** by exchanging Hellos, every **10 seconds** on Ethernet, with a **40-second** dead timer. These must match on both sides: area, subnet, **hello and dead timers**, authentication and MTU. Router IDs must be different.\n\nOn a shared Ethernet segment, routers elect a **DR** and **BDR** to cut down updates: the highest interface **priority** wins, then the highest router ID. Priority **0** means never DR.\n\n**OSPFv3** does the same job for IPv6, enabled per interface: `ipv6 ospf 1 area 0`.', 6, 70, 0),
(19, 2, 8, 'Gateways and first-hop redundancy', 'Every host sends traffic for other networks to its **default gateway**. If that one router fails, the whole subnet is cut off, even with a second router sitting right there.\n\nA **first-hop redundancy protocol (FHRP)** fixes this. Two or more routers share a **virtual IP** (and virtual MAC) address, and hosts use the virtual IP as their gateway. One router answers for it; if it fails, another takes over and the hosts never notice.\n\n- **HSRP** (Cisco): one **active** and one **standby** router. The highest **priority** (default 100) wins, then the highest IP. With **preempt**, a higher-priority router takes the active role back when it returns.\n- **VRRP** (open standard): one **master** and one or more backups.\n- **GLBP** (Cisco): shares the load across several gateways at once.\n\nIf a PC can reach its own subnet but nothing beyond it, check its default gateway first.', 5, 70, 0),
(20, 3, 1, 'NAT, DHCP and DNS', '**NAT** swaps private addresses for public ones at the edge of the network. Its four terms:\n\n- **Inside local**: a host\'s private address, as seen inside.\n- **Inside global**: the public address it appears as outside.\n- **Outside global**: an outside host\'s real public address.\n- **Outside local**: that outside host as seen from inside (usually the same).\n\n**PAT** (NAT overload) lets many inside hosts share **one** public address, telling them apart by **port number**. It\'s what nearly every home router does.\n\n**DHCP** gives hosts their addresses in four steps: **Discover, Offer, Request, Acknowledgement**. Discover is a broadcast, so it can\'t cross a router by itself. `ip helper-address` on the router relays it to a DHCP server on another subnet.\n\n**DNS** turns names into addresses, over **UDP port 53** (TCP for large replies). Common records:\n\n- **A** name to IPv4, **AAAA** name to IPv6\n- **CNAME** an alias for another name\n- **MX** the mail server for a domain', 5, 70, 0),
(21, 3, 2, 'NTP, SNMP, QoS and ICMP', '**NTP** keeps clocks in step, so logs from different devices line up. A device\'s **stratum** is its distance from a reference clock: stratum 1 is attached to one, and every hop adds one. Lower is better.\n\n**SNMP** lets a management station watch devices. The manager **polls** them (get), and devices send **traps** on their own when something happens. Only **SNMPv3** adds proper authentication and encryption; v1 and v2c send a community string in plain text.\n\n**QoS** decides which traffic goes first when a link is busy. Voice needs low delay, low jitter and almost no loss, so it gets **Low Latency Queuing (LLQ)**, a strict priority queue. Traffic is classified and marked (DSCP) at the edge, then queued accordingly.\n\n**ICMP** carries network messages:\n\n- **Echo request / echo reply**: what `ping` uses.\n- **Destination unreachable**: no route, or the port is closed.\n- **Time exceeded**: a packet\'s TTL reached zero.\n\n**Traceroute** sends packets with TTL 1, 2, 3... Each router that drops one sends back *time exceeded*, and that reveals the path.', 5, 70, 0),
(22, 3, 3, 'Threats, passwords, AAA and VPNs', 'Security has its own vocabulary:\n\n- **Vulnerability**: a weakness.\n- **Threat**: a danger that could use it.\n- **Exploit**: the actual way to use it.\n- **Mitigation**: what you do to reduce the risk.\n\nCommon attacks include phishing, malware, man-in-the-middle and **denial of service**. A **DDoS** floods the target from many compromised machines at once.\n\nProtect device access:\n\n- `enable secret` stores a strongly hashed password. `enable password` and `service password-encryption` are weak.\n- Use SSH, not Telnet, and local or central user accounts.\n\n**AAA** answers three questions: **Authentication** (who are you?), **Authorisation** (what may you do?) and **Accounting** (what did you do?). Devices check with a server over **RADIUS** (encrypts only the password) or **TACACS+** (encrypts the whole message and handles each A separately, which suits device administration).\n\nA **VPN** sends traffic through an encrypted tunnel. **Site-to-site** IPsec VPNs join whole networks; **remote-access** VPNs connect individual users.', 5, 70, 0),
(23, 3, 4, 'ACLs and firewalls', 'An **access control list** is an ordered list of permit and deny lines. The router checks each packet from the top and stops at the **first match**. Every ACL ends with an invisible **deny any**, so a list with only deny lines blocks everything.\n\n- **Standard ACLs** (1-99) match the **source address only**. Place them **close to the destination**, or you\'ll block too much.\n- **Extended ACLs** (100-199) match source, destination, protocol and port. Place them **close to the source**, so unwanted traffic dies early.\n\nACLs use **wildcard masks**, the inverse of a subnet mask: 0 means \"must match\" and 1 means \"ignore\". So /24 is `0.0.0.255`.\n\n```\naccess-list 101 deny tcp any host 10.1.1.10 eq 23\naccess-list 101 permit ip any any\n```\n\nA **stateful firewall** goes further than an ACL: it tracks each connection and automatically lets the return traffic back in for sessions started from inside. Next-generation firewalls also inspect applications and block known threats.', 5, 70, 0),
(24, 3, 5, 'Layer 2 and wireless security', 'Attacks inside the LAN need switch features to stop them:\n\n- **MAC flooding** fills the switch\'s MAC table with fake addresses, so it floods every frame everywhere. **Port security** limits MACs per port.\n- A **rogue DHCP server** hands out a fake gateway. **DHCP snooping** only trusts DHCP replies from ports you mark **trusted** (toward the real server), and builds a table of who got which address.\n- **ARP spoofing** lies about which MAC owns an IP. **Dynamic ARP Inspection (DAI)** checks ARP messages against the DHCP snooping table.\n- **VLAN hopping** abuses trunk negotiation. Set access ports to `switchport mode access`, turn off DTP with `switchport nonegotiate`, and use an unused native VLAN.\n\n**Wireless security**: never use **WEP**. **WPA2** uses AES with CCMP; **WPA3** replaces the pre-shared key handshake with **SAE**, which resists password guessing. **Personal** mode shares one passphrase; **Enterprise** mode has each user log in through 802.1X and a RADIUS server.', 5, 70, 0),
(25, 3, 6, 'SDN controllers and REST APIs', 'Every network device has three **planes**:\n\n- **Data plane**: forwards the actual packets and frames.\n- **Control plane**: decides where traffic should go (routing protocols, STP).\n- **Management plane**: how admins reach and configure it (SSH, SNMP).\n\n**Software-defined networking (SDN)** moves much of the control plane to a central **controller**, such as Cisco DNA Center or ACI. The controller talks to devices through **southbound APIs** (like NETCONF or OpenFlow), and to your apps and scripts through **northbound APIs**, usually REST.\n\nA **REST API** works over HTTP. The method says what to do:\n\n- **GET** read, **POST** create, **PUT** update or replace, **DELETE** delete.\n\nThe status code says how it went: **200** OK, **201** created, **401** not authenticated, **404** not found, **500** server error.', 4, 70, 0),
(26, 3, 7, 'JSON and YAML', 'APIs and automation tools pass data around as text.\n\n**JSON** is built from:\n\n- **objects** in curly braces: `{\"hostname\": \"R1\", \"mtu\": 1500}`\n- **arrays** in square brackets: `[10, 20, 30]`\n- **strings** in double quotes, plus numbers, `true`, `false` and `null`.\n\nKeys must be in double quotes, and there\'s no comma after the last item. Objects can nest, so to read a value you follow the path: `device` → `ports` → the second item → `status`.\n\n**YAML** holds the same kind of data with less punctuation. It uses **indentation** for structure, `key: value` pairs, and `- ` for list items. Ansible playbooks are written in YAML.\n\n```\ninterface: Gi0/1\nenabled: true\nvlans:\n  - 10\n  - 20\n```', 4, 70, 0),
(27, 3, 8, 'Ansible, Puppet and Chef', 'Configuring a hundred switches by hand is slow and error-prone. **Configuration management tools** describe the configuration you want once, then apply it everywhere.\n\n- **Ansible**: **agentless**. It pushes changes from a control node over SSH. Playbooks are written in **YAML**.\n- **Puppet**: **agent-based**. Devices pull their configuration from a server. Manifests are in Puppet\'s own language.\n- **Chef**: **agent-based**. Recipes and cookbooks are written in **Ruby**.\n\nThey help stop **configuration drift**: devices slowly differing from the standard because of one-off manual changes.\n\nGood automation is **idempotent**: running it a second time changes nothing if the device is already in the desired state, so it\'s safe to run again and again.', 4, 70, 0);

-- --------------------------------------------------------

--
-- Table structure for table `level_progress`
--

CREATE TABLE `level_progress` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `level_id` int(10) UNSIGNED NOT NULL,
  `best_pct` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `completed_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `login_failures`
--

CREATE TABLE `login_failures` (
  `id` int(10) UNSIGNED NOT NULL,
  `username` varchar(190) NOT NULL,
  `ip` varchar(45) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `messages`
--

CREATE TABLE `messages` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `sender` varchar(32) NOT NULL,
  `body` varchar(400) NOT NULL,
  `amount` bigint(20) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `read_at` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `mock_exams`
--

CREATE TABLE `mock_exams` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `worlds` varchar(64) NOT NULL,
  `total` tinyint(3) UNSIGNED NOT NULL,
  `correct` tinyint(3) UNSIGNED NOT NULL,
  `pct` tinyint(3) UNSIGNED NOT NULL,
  `seconds` smallint(5) UNSIGNED NOT NULL,
  `timed_out` tinyint(1) NOT NULL DEFAULT 0,
  `topics` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`topics`)),
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `music_tracks`
--

CREATE TABLE `music_tracks` (
  `id` int(10) UNSIGNED NOT NULL,
  `kind` enum('synth','file') NOT NULL,
  `synth_key` varchar(32) DEFAULT NULL,
  `title` varchar(80) NOT NULL,
  `artist` varchar(80) NOT NULL DEFAULT '',
  `licence` varchar(200) NOT NULL DEFAULT '',
  `file` varchar(80) DEFAULT NULL,
  `mime` varchar(40) DEFAULT NULL,
  `bytes` int(10) UNSIGNED DEFAULT NULL,
  `enabled` tinyint(1) NOT NULL DEFAULT 1,
  `sort_order` smallint(6) NOT NULL DEFAULT 100,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `music_tracks`
--

INSERT INTO `music_tracks` (`id`, `kind`, `synth_key`, `title`, `artist`, `licence`, `file`, `mime`, `bytes`, `enabled`, `sort_order`, `created_at`) VALUES
(1, 'synth', 'garage-boot', 'Garage Boot', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 10, '2026-12-01 06:44:05'),
(2, 'synth', 'packet-flow', 'Packet Flow', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 20, '2026-12-01 06:44:05'),
(3, 'synth', 'night-shift', 'Night Shift', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 30, '2026-12-01 06:44:05'),
(4, 'synth', 'server-hum', 'Server Room Hum', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 40, '2026-12-01 06:44:05'),
(5, 'synth', 'firewall', 'Firewall', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 50, '2026-12-01 06:44:05'),
(6, 'synth', 'coffee-break', 'Coffee Break', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 60, '2026-12-01 06:46:09'),
(7, 'synth', 'rainy-router', 'Rainy Router', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 70, '2026-12-01 06:46:09'),
(8, 'synth', 'late-night-lab', 'Late Night Lab', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 80, '2026-12-01 06:46:09'),
(9, 'synth', 'patch-panel-blues', 'Patch Panel Blues', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 90, '2026-12-01 06:46:09'),
(10, 'synth', 'uptime-bossa', 'Uptime Bossa', 'NetForge', 'Original, composed for NetForge', NULL, NULL, NULL, 1, 100, '2026-12-01 06:46:09');

-- --------------------------------------------------------

--
-- Table structure for table `objectives`
--

CREATE TABLE `objectives` (
  `id` int(10) UNSIGNED NOT NULL,
  `sort_order` smallint(6) NOT NULL,
  `title` varchar(120) NOT NULL,
  `goal` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`goal`)),
  `reward_credits` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `reward_xp` int(10) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `objectives`
--

INSERT INTO `objectives` (`id`, `sort_order`, `title`, `goal`, `reward_credits`, `reward_xp`) VALUES
(1, 10, 'Set up your laptop on the workbench', '{\"type\":\"place\",\"item\":\"laptop\"}', 0, 0),
(2, 50, 'Open Learn (L) and finish your first lesson', '{\"type\":\"level\",\"world\":0,\"level\":1}', 0, 0),
(3, 60, 'Pass the Garage exam', '{\"type\":\"world\",\"world\":0}', 0, 0),
(4, 20, 'Buy a home router and put it on the shelf', '{\"type\":\"place\",\"item\":\"home_router\"}', 0, 0),
(5, 30, 'Buy copper cables, then link the ISP box to the router’s WAN port', '{\"type\":\"link\",\"a\":\"isp_box\",\"b\":\"home_router\",\"cable\":\"copper\"}', 0, 0),
(6, 40, 'Connect your laptop to a router LAN port', '{\"type\":\"link\",\"a\":\"laptop\",\"b\":\"home_router\",\"cable\":\"copper\"}', 0, 0);

-- --------------------------------------------------------

--
-- Table structure for table `password_resets`
--

CREATE TABLE `password_resets` (
  `token_hash` char(64) NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `expires_at` datetime NOT NULL,
  `used_at` datetime DEFAULT NULL,
  `created_by` int(10) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `progress`
--

CREATE TABLE `progress` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `objective_id` int(10) UNSIGNED NOT NULL,
  `completed_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `questions`
--

CREATE TABLE `questions` (
  `id` int(10) UNSIGNED NOT NULL,
  `world_id` int(10) UNSIGNED NOT NULL,
  `level_id` int(10) UNSIGNED DEFAULT NULL,
  `type` enum('mcq','matching','ordering','fill','blitz','subnet') NOT NULL,
  `prompt` text NOT NULL,
  `payload` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`payload`)),
  `answer` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`answer`)),
  `explanation` text NOT NULL,
  `topic` varchar(64) NOT NULL,
  `rating` smallint(6) NOT NULL DEFAULT 1000,
  `answered` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `archived` tinyint(1) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `questions`
--

INSERT INTO `questions` (`id`, `world_id`, `level_id`, `type`, `prompt`, `payload`, `answer`, `explanation`, `topic`, `rating`, `answered`, `archived`) VALUES
(1, 1, 1, 'mcq', 'Which of these is an intermediary device?', '{\"options\":[\"Switch\",\"Laptop\",\"Printer\",\"IP phone\"]}', '{\"correct\":0}', 'A switch connects end devices and forwards data between them. Laptops, printers and IP phones are end devices.', 'Network components', 800, 0, 0),
(2, 1, 1, 'mcq', 'What is a host on a network?', '{\"options\":[\"Any end device that sends or receives data\",\"A device that only forwards data\",\"The cable between two switches\",\"The company that provides internet access\"]}', '{\"correct\":0}', 'Hosts are end devices: they are the source or destination of data.', 'Network components', 850, 0, 0),
(3, 1, 1, 'matching', 'Match each item to its role in the network.', '{\"left\":[\"Laptop\",\"Router\",\"Fibre-optic cable\",\"Wireless access point\"],\"right\":[\"End device\",\"Intermediary device that joins networks\",\"Media that carries light\",\"Intermediary device that connects wireless hosts\"]}', NULL, 'Laptops are end devices; routers join networks; fibre carries pulses of light; access points connect wireless hosts to the network.', 'Network components', 950, 0, 0),
(4, 1, 1, 'fill', 'In the client-server model, the host that provides a service is the ___, and the host that requests it is the ___.', '{\"text\":\"In the client-server model, the host that provides a service is the ___, and the host that requests it is the ___.\"}', '{\"blanks\":[[\"server\"],[\"client\"]]}', 'Servers provide services such as web pages or files; clients request them.', 'Client-server', 900, 0, 0),
(5, 1, 1, 'mcq', 'What is a drawback of a peer-to-peer network?', '{\"options\":[\"It’s hard to scale and secure\",\"It needs a dedicated server\",\"It’s expensive to set up\",\"Devices can’t share files\"]}', '{\"correct\":0}', 'Peer-to-peer networks have no central server to manage users and security, so they don’t scale well.', 'Client-server', 1000, 0, 0),
(6, 1, 1, 'mcq', 'Which network media carries data as pulses of light?', '{\"options\":[\"Fibre-optic cable\",\"Copper twisted-pair\",\"Coaxial cable\",\"Wireless\"]}', '{\"correct\":0}', 'Fibre-optic cable sends light through glass or plastic fibres. Copper uses electrical signals; wireless uses radio waves.', 'Network media', 850, 0, 0),
(7, 1, 2, 'mcq', 'Which best describes a LAN?', '{\"options\":[\"A network covering a small area, run by one organisation\",\"A network linking cities, run by service providers\",\"The worldwide network of networks\",\"A private network for outside suppliers\"]}', '{\"correct\":0}', 'LANs cover a small geographic area such as a home or office, under one administration.', 'Network types', 800, 0, 0),
(8, 1, 2, 'matching', 'Match each network type to its description.', '{\"left\":[\"Intranet\",\"Extranet\",\"Internet\",\"WAN\"],\"right\":[\"Private network for an organisation’s members\",\"Gives outside partners secure access\",\"Worldwide network of networks\",\"Links LANs over long distances\"]}', NULL, 'Intranets are internal, extranets extend access to partners, the internet is global, and WANs connect distant LANs.', 'Network types', 1000, 0, 0),
(9, 1, 2, 'mcq', 'Which network quality lets traffic take another path when a link fails?', '{\"options\":[\"Fault tolerance\",\"Scalability\",\"Quality of service\",\"Confidentiality\"]}', '{\"correct\":0}', 'Fault-tolerant networks have redundant paths so a single failure doesn’t stop communication.', 'Reliable networks', 950, 0, 0),
(10, 1, 2, 'fill', 'The company that connects your home to the internet is called an ___.', '{\"text\":\"The company that connects your home to the internet is called an ___.\"}', '{\"blanks\":[[\"isp\",\"internet service provider\"]]}', 'An ISP (internet service provider) connects homes and businesses to the internet.', 'Internet access', 850, 0, 0),
(11, 1, 2, 'ordering', 'Order these networks from the smallest area to the largest.', '{\"items\":[\"Home LAN\",\"Campus network\",\"WAN between cities\",\"The internet\"]}', NULL, 'A home LAN is smallest, a campus spans several buildings, a WAN links cities, and the internet spans the world.', 'Network types', 900, 0, 0),
(12, 1, 2, 'mcq', 'What is QoS (quality of service) mainly used for?', '{\"options\":[\"Prioritising time-sensitive traffic such as voice and video\",\"Encrypting data on the network\",\"Adding switches as the network grows\",\"Assigning IP addresses to hosts\"]}', '{\"correct\":0}', 'QoS gives priority to traffic that suffers from delay, like voice calls and video.', 'Reliable networks', 1050, 0, 0),
(13, 1, 3, 'mcq', 'Which prompt shows privileged EXEC mode?', '{\"options\":[\"Switch#\",\"Switch>\",\"Switch(config)#\",\"Switch(config-if)#\"]}', '{\"correct\":0}', 'The # prompt with no (config) means privileged EXEC. > is user EXEC.', 'IOS modes', 900, 0, 0),
(14, 1, 3, 'ordering', 'Put these commands in order to rename a switch to S1, starting from user EXEC mode.', '{\"items\":[\"enable\",\"configure terminal\",\"hostname S1\"]}', NULL, 'enable moves to privileged EXEC, configure terminal to global config, where hostname can be set.', 'IOS modes', 950, 0, 0),
(15, 1, 3, 'fill', 'To save the running configuration so it survives a reboot, enter: copy running-config ___', '{\"text\":\"To save the running configuration so it survives a reboot, enter: copy running-config ___\"}', '{\"blanks\":[[\"startup-config\"]]}', 'The startup-config is stored in NVRAM and loaded at boot.', 'Basic configuration', 1050, 0, 0),
(16, 1, 3, 'mcq', 'Which remote access method encrypts the session?', '{\"options\":[\"SSH\",\"Telnet\",\"Console\",\"AUX\"]}', '{\"correct\":0}', 'SSH encrypts the whole session. Telnet sends everything, including passwords, in plain text.', 'Device access', 950, 0, 0),
(17, 1, 3, 'mcq', 'Why use the console port to set up a new switch?', '{\"options\":[\"It works before the switch has any network settings\",\"It’s the fastest way to copy files\",\"It encrypts all traffic\",\"It’s the only way to reach privileged EXEC\"]}', '{\"correct\":0}', 'The console port is out-of-band: it needs no IP address, so it works on a brand-new device.', 'Device access', 1000, 0, 0),
(18, 1, 3, 'matching', 'Match each IOS mode to what it’s for.', '{\"left\":[\"User EXEC\",\"Privileged EXEC\",\"Global configuration\",\"Interface configuration\"],\"right\":[\"Basic monitoring only\",\"All show commands, reached with enable\",\"Change device-wide settings\",\"Settings for a single port\"]}', NULL, 'Each mode gives more control than the one before it.', 'IOS modes', 1100, 0, 0),
(19, 1, 4, 'blitz', 'Binary to decimal, 4 bits', '{\"mode\":\"bin2dec\",\"bits\":4,\"seconds\":20}', NULL, 'Add the place values 8, 4, 2, 1 wherever there’s a 1.', 'Binary conversion', 750, 0, 0),
(20, 1, 4, 'blitz', 'Binary to decimal, 8 bits', '{\"mode\":\"bin2dec\",\"bits\":8,\"seconds\":20}', NULL, 'Add the place values 128 to 1 wherever there’s a 1.', 'Binary conversion', 950, 0, 0),
(21, 1, 4, 'blitz', 'Decimal to binary, 4 bits', '{\"mode\":\"dec2bin\",\"bits\":4,\"seconds\":20}', NULL, 'Subtract 8, 4, 2, 1 from left to right, writing 1 when it fits.', 'Binary conversion', 850, 0, 0),
(22, 1, 4, 'blitz', 'Decimal to binary, 8 bits', '{\"mode\":\"dec2bin\",\"bits\":8,\"seconds\":20}', NULL, 'Subtract 128 to 1 from left to right, writing 1 when it fits.', 'Binary conversion', 1100, 0, 0),
(23, 1, 4, 'mcq', 'What is the place value of the leftmost bit in an octet?', '{\"options\":[\"128\",\"255\",\"256\",\"64\"]}', '{\"correct\":0}', 'The eight place values are 128, 64, 32, 16, 8, 4, 2, 1.', 'Binary conversion', 800, 0, 0),
(24, 1, 4, 'mcq', 'What is the largest decimal value one octet can hold?', '{\"options\":[\"255\",\"256\",\"128\",\"1024\"]}', '{\"correct\":0}', 'All eight bits set: 128+64+32+16+8+4+2+1 = 255.', 'Binary conversion', 850, 0, 0),
(25, 1, 5, 'subnet', 'Usable hosts for a prefix', '{\"mode\":\"hosts\",\"minPrefix\":24,\"maxPrefix\":30}', NULL, 'Usable hosts = 2^(32 − prefix) − 2.', 'Subnetting', 900, 0, 0),
(26, 1, 5, 'subnet', 'Mask from a prefix', '{\"mode\":\"mask\",\"minPrefix\":16,\"maxPrefix\":30}', NULL, 'Write the prefix as 1-bits from the left, then convert each octet to decimal.', 'Subnetting', 950, 0, 0),
(27, 1, 5, 'subnet', 'Network address, /24 to /30', '{\"mode\":\"network\",\"minPrefix\":24,\"maxPrefix\":30}', NULL, 'Find the block size (256 − last mask octet) and round the host down to a multiple of it.', 'Subnetting', 1050, 0, 0),
(28, 1, 5, 'subnet', 'Broadcast address, /24 to /30', '{\"mode\":\"broadcast\",\"minPrefix\":24,\"maxPrefix\":30}', NULL, 'The broadcast is the next network address minus one.', 'Subnetting', 1150, 0, 0),
(29, 1, 5, 'subnet', 'Network address, /16 to /23', '{\"mode\":\"network\",\"minPrefix\":16,\"maxPrefix\":23}', NULL, 'Here the interesting octet is the third one: find its block size and round down.', 'Subnetting', 1300, 0, 0),
(30, 1, 6, 'mcq', 'At which OSI layer do routers work?', '{\"options\":[\"Layer 3\",\"Layer 2\",\"Layer 1\",\"Layer 7\"]}', '{\"correct\":0}', 'Routers forward packets between networks by IP address, which is Layer 3 (Network). Switches work at Layer 2.', 'OSI model', 850, 0, 0),
(31, 1, 6, 'mcq', 'Which layer adds MAC addresses?', '{\"options\":[\"Data link\",\"Network\",\"Transport\"]}', '{\"correct\":0}', 'The data link layer (Layer 2) builds frames with source and destination MAC addresses. The network layer adds IP addresses.', 'OSI model', 900, 0, 0),
(32, 1, 6, 'ordering', 'Order the layers from 1 to 4.', '{\"items\":[\"Physical\",\"Data link\",\"Network\",\"Transport\"]}', NULL, 'From the bottom: Physical (1), Data link (2), Network (3), Transport (4).', 'OSI model', 900, 0, 0),
(33, 1, 6, 'matching', 'Match each layer to its PDU.', '{\"left\":[\"Transport\",\"Network\",\"Data link\"],\"right\":[\"Segment\",\"Packet\",\"Frame\"]}', NULL, 'Each layer names its unit of data: segments at Transport, packets at Network, frames at Data link.', 'PDUs', 1000, 0, 0),
(34, 1, 6, 'fill', 'Adding headers as data moves down the stack is called ___.', '{\"text\":\"Adding headers as data moves down the stack is called ___.\"}', '{\"blanks\":[[\"encapsulation\"]]}', 'Each layer wraps the data in its own header on the way down; the receiver removes them on the way up (de-encapsulation).', 'Encapsulation', 950, 0, 0),
(35, 1, 7, 'mcq', 'How long is an Ethernet MAC address?', '{\"options\":[\"48 bits (12 hex digits)\",\"32 bits (4 octets)\",\"64 bits (16 hex digits)\",\"128 bits (32 hex digits)\"]}', '{\"correct\":0}', 'A MAC address is 48 bits, written as 12 hexadecimal digits. 32 bits is an IPv4 address and 128 bits is IPv6.', 'MAC addresses', 800, 0, 0),
(36, 1, 7, 'mcq', 'A switch receives a frame for a MAC address that isn’t in its MAC address table. What does it do?', '{\"options\":[\"Floods it out of every port except the one it arrived on\",\"Drops the frame\",\"Sends it back to the sender\",\"Forwards it to the default gateway\"]}', '{\"correct\":0}', 'An unknown unicast is flooded so it still reaches the right host. When that host replies, the switch learns its port.', 'Switching', 900, 0, 0),
(37, 1, 7, 'mcq', 'What is ARP used for?', '{\"options\":[\"Finding the MAC address that goes with a known IPv4 address on the local network\",\"Finding the IPv4 address that goes with a known MAC address\",\"Giving hosts an IP address automatically\",\"Turning names like cisco.com into IP addresses\"]}', '{\"correct\":0}', 'ARP resolves a local IPv4 address to a MAC address so a frame can be built. DHCP hands out addresses and DNS resolves names.', 'ARP', 850, 0, 0),
(38, 1, 7, 'fill', 'An ARP request is sent as a ___ frame, and the ARP reply comes back as a ___ frame.', '{\"text\":\"An ARP request is sent as a ___ frame, and the ARP reply comes back as a ___ frame.\"}', '{\"blanks\":[[\"broadcast\"],[\"unicast\"]]}', 'The asker doesn’t know the MAC yet, so the request goes to everyone (FF:FF:FF:FF:FF:FF). The owner answers the asker directly.', 'ARP', 1000, 0, 0),
(39, 1, 7, 'matching', 'Match each Ethernet frame field to what it holds.', '{\"left\":[\"Destination MAC\",\"Source MAC\",\"EtherType\",\"FCS\"],\"right\":[\"Where the frame is going\",\"Who sent the frame\",\"Which Layer 3 protocol is inside\",\"A check for errors in the frame\"]}', NULL, 'The switch forwards on the destination MAC, learns from the source MAC, and drops frames whose FCS check fails.', 'Ethernet frames', 1050, 0, 0),
(40, 1, 8, 'mcq', 'Which cable joins a PC to a switch port without Auto-MDIX?', '{\"options\":[\"Straight-through\",\"Crossover\",\"Console (rollover)\",\"Single-mode fibre\"]}', '{\"correct\":0}', 'A PC (MDI) and a switch (MDI-X) are unlike devices, so a straight-through cable lines their transmit and receive pairs up.', 'Cabling', 800, 0, 0),
(41, 1, 8, 'mcq', 'Two switches without Auto-MDIX need a copper link between them. Which cable works?', '{\"options\":[\"Crossover\",\"Straight-through\",\"Console (rollover)\",\"Coaxial\"]}', '{\"correct\":0}', 'Both switch ports are MDI-X, so the cable has to swap the pairs: a crossover.', 'Cabling', 850, 0, 0),
(42, 1, 8, 'matching', 'Match each cable to where it fits best.', '{\"left\":[\"Cat5e copper\",\"Cat6a copper\",\"Multimode fibre\",\"Single-mode fibre\"],\"right\":[\"1 Gbps to desks, up to 100 m\",\"10 Gbps over copper, up to 100 m\",\"Shorter fibre runs inside a building\",\"Long links between buildings or sites\"]}', NULL, 'Copper is limited to 100 m. Single-mode fibre’s narrow core carries light much further than multimode.', 'Cabling', 950, 0, 0),
(43, 1, 8, 'mcq', '`show interfaces` reports \"GigabitEthernet0/1 is up, line protocol is down\". What does that tell you?', '{\"options\":[\"The physical link works, but something at Layer 2 doesn’t\",\"The cable is unplugged\",\"Someone shut the interface down\",\"Everything is working normally\"]}', '{\"correct\":0}', 'The first \"up\" is Layer 1 and the line protocol is Layer 2. Down/down points at the cable; administratively down means `shutdown`.', 'Interfaces', 1100, 0, 0),
(44, 1, 8, 'mcq', 'A link works but is very slow, and the interface shows late collisions. What is the most likely cause?', '{\"options\":[\"A duplex mismatch between the two ends\",\"The wrong VLAN on the port\",\"A missing default gateway\",\"A DNS server that is down\"]}', '{\"correct\":0}', 'When one side runs half duplex and the other full, the half-duplex side sees late collisions and throughput drops.', 'Interfaces', 1150, 0, 0),
(45, 1, 9, 'mcq', 'Which of these is a private IPv4 address?', '{\"options\":[\"172.16.5.4\",\"172.32.1.1\",\"11.0.0.1\",\"192.169.1.1\"]}', '{\"correct\":0}', 'The private ranges are 10.0.0.0/8, 172.16.0.0 to 172.31.255.255, and 192.168.0.0/16. 172.32.1.1 is just outside the 172.16/12 block.', 'IPv4 addressing', 900, 0, 0),
(46, 1, 9, 'mcq', 'A laptop shows the address 169.254.20.7. What most likely happened?', '{\"options\":[\"It couldn’t reach a DHCP server, so it gave itself a link-local address\",\"Someone set that address by hand\",\"It is using its loopback address\",\"It joined a multicast group\"]}', '{\"correct\":0}', '169.254.0.0/16 is APIPA. A host picks one when DHCP fails, which lets it talk only to its own link.', 'IPv4 addressing', 950, 0, 0),
(47, 1, 9, 'matching', 'Match each address to what it is.', '{\"left\":[\"10.0.0.0/8\",\"127.0.0.1\",\"224.0.0.5\",\"255.255.255.255\"],\"right\":[\"A private range\",\"Loopback, the host itself\",\"Multicast\",\"Broadcast to the local network\"]}', NULL, '224.0.0.0/4 is multicast (224.0.0.5 is used by OSPF). 255.255.255.255 never leaves the local network.', 'IPv4 addressing', 1000, 0, 0),
(48, 1, 9, 'fill', 'A host’s default gateway must be in the ___ subnet as the host.', '{\"text\":\"A host’s default gateway must be in the ___ subnet as the host.\"}', '{\"blanks\":[[\"same\"]]}', 'A host can only reach its gateway directly, so the gateway’s address has to sit in the host’s own subnet.', 'Default gateway', 850, 0, 0),
(49, 1, 10, 'mcq', 'How long is an IPv6 address?', '{\"options\":[\"128 bits\",\"32 bits\",\"48 bits\",\"64 bits\"]}', '{\"correct\":0}', 'IPv6 addresses are 128 bits. A /64 prefix is common, leaving 64 bits for the interface ID.', 'IPv6 addressing', 800, 0, 0),
(50, 1, 10, 'mcq', 'What is the shortest correct form of 2001:0db8:0000:0000:0000:0000:0000:0001?', '{\"options\":[\"2001:db8::1\",\"2001:db8::0::1\",\"2001:db8:1\",\"2001:db8:0:0:1\"]}', '{\"correct\":0}', 'Drop leading zeros, then replace the run of zero groups with :: once. Using :: twice would be ambiguous, and leaving groups out without :: changes the address.', 'IPv6 addressing', 950, 0, 0),
(51, 1, 10, 'matching', 'Match each IPv6 prefix to its address type.', '{\"left\":[\"2000::/3\",\"FE80::/10\",\"FC00::/7\",\"FF00::/8\"],\"right\":[\"Global unicast\",\"Link-local\",\"Unique local\",\"Multicast\"]}', NULL, 'Global unicast is routable on the internet, link-local stays on one link, unique local is private, and FF00::/8 is multicast.', 'IPv6 addressing', 1050, 0, 0),
(52, 1, 10, 'mcq', 'IPv6 has no ARP. What finds a neighbour’s MAC address instead?', '{\"options\":[\"Neighbor Discovery Protocol (NDP), part of ICMPv6\",\"DHCPv6\",\"A broadcast ARP request\",\"EUI-64\"]}', '{\"correct\":0}', 'NDP’s Neighbor Solicitation and Advertisement messages do ARP’s job, sent to multicast addresses instead of broadcast.', 'IPv6 addressing', 1000, 0, 0),
(53, 1, 10, 'fill', 'With SLAAC, a host takes the network ___ from a Router Advertisement and creates its own interface ID.', '{\"text\":\"With SLAAC, a host takes the network ___ from a Router Advertisement and creates its own interface ID.\"}', '{\"blanks\":[[\"prefix\",\"network prefix\"]]}', 'SLAAC means no DHCP server is needed for the address: the router advertises the prefix, and the host fills in the last 64 bits itself.', 'IPv6 addressing', 1100, 0, 0),
(54, 1, 11, 'mcq', 'Which 2.4 GHz Wi-Fi channels don’t overlap each other?', '{\"options\":[\"1, 6 and 11\",\"1, 2 and 3\",\"1, 3 and 5\",\"6, 7 and 8\"]}', '{\"correct\":0}', 'Each 2.4 GHz channel is about 22 MHz wide but only 5 MHz apart, so only channels five apart, like 1, 6 and 11, stay clear of each other.', 'Wireless basics', 900, 0, 0),
(55, 1, 11, 'mcq', 'What is an SSID?', '{\"options\":[\"The name of a wireless network\",\"The MAC address of an access point’s radio\",\"The encryption key for the network\",\"The channel the network uses\"]}', '{\"correct\":0}', 'The SSID is the network name clients see. The radio’s MAC address is the BSSID.', 'Wireless basics', 750, 0, 0),
(56, 1, 11, 'mcq', 'What is a type 1 hypervisor?', '{\"options\":[\"One that runs directly on the server hardware\",\"One that runs as an app on a normal operating system\",\"A program that runs containers\",\"A virtual switch inside a VM\"]}', '{\"correct\":0}', 'Type 1 (bare metal) hypervisors like ESXi run on the hardware itself. Type 2, like VirtualBox, runs on top of an OS.', 'Virtualisation', 950, 0, 0),
(57, 1, 11, 'matching', 'Match each cloud service model to what you get.', '{\"left\":[\"SaaS\",\"PaaS\",\"IaaS\"],\"right\":[\"Finished software you just use, like webmail\",\"A platform to deploy your own code on\",\"Virtual servers, storage and networks to run yourself\"]}', NULL, 'The further from IaaS toward SaaS, the more the provider manages for you.', 'Cloud', 1000, 0, 0),
(58, 1, 11, 'mcq', 'How do containers differ from virtual machines?', '{\"options\":[\"Containers share the host’s OS kernel, so they are lighter\",\"Each container carries its own full operating system\",\"Containers need a type 1 hypervisor to run\",\"Containers can’t use the network\"]}', '{\"correct\":0}', 'A VM includes a whole guest OS; containers package just the app and its libraries and share the host’s kernel.', 'Virtualisation', 1050, 0, 0),
(59, 2, 12, 'mcq', 'What does putting ports in different VLANs do?', '{\"options\":[\"Splits the switch into separate broadcast domains\",\"Doubles the speed of each port\",\"Joins two routers together\",\"Encrypts traffic between ports\"]}', '{\"correct\":0}', 'Each VLAN is its own broadcast domain: a broadcast in VLAN 10 never reaches VLAN 20.', 'VLANs', 800, 0, 0),
(60, 2, 12, 'mcq', 'What does 802.1Q add to a frame on a trunk?', '{\"options\":[\"A 4-byte tag holding the VLAN ID\",\"A new IP header\",\"A second source MAC address\",\"An encrypted trailer\"]}', '{\"correct\":0}', 'The 802.1Q tag sits between the source MAC and the EtherType and carries a 12-bit VLAN ID.', 'Trunking', 900, 0, 0),
(61, 2, 12, 'mcq', 'What is special about the native VLAN on an 802.1Q trunk?', '{\"options\":[\"Its frames cross the trunk untagged\",\"Its frames are tagged twice\",\"Its frames are always dropped\",\"Only management traffic may use it\"]}', '{\"correct\":0}', 'Untagged frames on a trunk belong to the native VLAN, VLAN 1 unless you change it. Both ends must agree on it.', 'Trunking', 1000, 0, 0),
(62, 2, 12, 'fill', 'To make G0/2 an access port in VLAN 10: switchport mode ___, then switchport access vlan ___.', '{\"text\":\"To make G0/2 an access port in VLAN 10: switchport mode ___, then switchport access vlan ___.\"}', '{\"blanks\":[[\"access\"],[\"10\"]]}', '`switchport mode access` stops the port trunking, and `switchport access vlan 10` puts it in VLAN 10.', 'VLANs', 900, 0, 0),
(63, 2, 12, 'mcq', 'The 802.1Q VLAN ID field is 12 bits. Which VLAN IDs can you use?', '{\"options\":[\"1 to 4094\",\"1 to 1005 only\",\"0 to 255\",\"1 to 65535\"]}', '{\"correct\":0}', '12 bits give 0 to 4095, and 0 and 4095 are reserved. 1 to 1005 is the normal range; 1006 to 4094 is the extended range.', 'Trunking', 1100, 0, 0),
(64, 2, 12, 'mcq', 'Hosts in VLAN 10 need to reach hosts in VLAN 20. What do you need?', '{\"options\":[\"A Layer 3 device: a router or a Layer 3 switch\",\"Just a trunk between the switches\",\"Both VLANs set as the native VLAN\",\"Spanning Tree enabled\"]}', '{\"correct\":0}', 'VLANs are separate IP subnets, so traffic between them has to be routed: router-on-a-stick or SVIs on a Layer 3 switch.', 'Inter-VLAN routing', 950, 0, 0),
(65, 2, 12, 'ordering', 'Put the router-on-a-stick commands for VLAN 10 in order.', '{\"items\":[\"configure terminal\",\"interface g0/0.10\",\"encapsulation dot1Q 10\",\"ip address 192.168.10.1 255.255.255.0\"]}', NULL, 'A subinterface needs its 802.1Q encapsulation before IOS accepts an IP address on it.', 'Inter-VLAN routing', 1150, 0, 0),
(66, 2, 13, 'mcq', 'Why do switches run Spanning Tree Protocol?', '{\"options\":[\"To stop Layer 2 loops by blocking redundant paths\",\"To share traffic evenly across all links\",\"To assign ports to VLANs\",\"To route between subnets\"]}', '{\"correct\":0}', 'Without STP, redundant links would loop broadcasts forever. STP blocks some ports and unblocks them if a link fails.', 'Spanning Tree', 800, 0, 0),
(67, 2, 13, 'mcq', 'How is the root bridge chosen?', '{\"options\":[\"Lowest bridge ID: priority first, then MAC address\",\"Highest bridge ID\",\"The switch with the most ports\",\"The switch with the fastest uplink\"]}', '{\"correct\":0}', 'Lower wins. With every priority at the default, the oldest switch (lowest MAC) often wins, so set the priority yourself.', 'Spanning Tree', 900, 0, 0),
(68, 2, 13, 'mcq', 'What is the default STP bridge priority on a Cisco switch?', '{\"options\":[\"32768\",\"4096\",\"0\",\"65535\"]}', '{\"correct\":0}', 'The default is 32768. Priorities go up in steps of 4096; set 4096 or 0 to make a switch root.', 'Spanning Tree', 950, 0, 0),
(69, 2, 13, 'matching', 'Match each port role or feature to what it does.', '{\"left\":[\"Root port\",\"Designated port\",\"Alternate port\",\"PortFast\"],\"right\":[\"The switch’s best path toward the root bridge\",\"The forwarding port on each link\",\"A blocked backup path to the root\",\"Takes an access port straight to forwarding\"]}', NULL, 'Root and designated ports forward; alternate ports block until needed. PortFast is only for ports with end devices.', 'Spanning Tree', 1100, 0, 0),
(70, 2, 13, 'mcq', 'What does BPDU Guard do?', '{\"options\":[\"Error-disables a PortFast port that receives a BPDU\",\"Makes the switch the root bridge\",\"Speeds up STP on trunk ports\",\"Encrypts BPDUs between switches\"]}', '{\"correct\":0}', 'A BPDU on an end-device port means someone plugged in a switch. BPDU Guard shuts the port before it can cause a loop.', 'Spanning Tree', 1050, 0, 0),
(71, 2, 13, 'mcq', 'What does EtherChannel do?', '{\"options\":[\"Bundles several links into one logical link so STP doesn’t block them\",\"Carries several VLANs over one link\",\"Connects wireless access points to a controller\",\"Picks the best route to a network\"]}', '{\"correct\":0}', 'STP treats the bundle as one link, so all its member links forward and share the load.', 'EtherChannel', 950, 0, 0),
(72, 2, 13, 'matching', 'Match each EtherChannel option to what it is.', '{\"left\":[\"LACP\",\"PAgP\",\"Mode on\"],\"right\":[\"The open IEEE standard for negotiating a bundle\",\"Cisco’s own protocol for negotiating a bundle\",\"Forms the bundle with no negotiation at all\"]}', NULL, 'LACP (active/passive) and PAgP (desirable/auto) check both ends agree. Mode on skips the checks, so a mismatch can cause a loop.', 'EtherChannel', 1150, 0, 0),
(73, 2, 14, 'mcq', 'In a lightweight AP design, what does the Wireless LAN Controller do?', '{\"options\":[\"Centrally configures and manages many APs\",\"Broadcasts the SSID itself\",\"Hands out IP addresses by DHCP only\",\"Connects the network to the internet\"]}', '{\"correct\":0}', 'Lightweight APs get their settings from the WLC, which also manages channels, power and roaming.', 'WLAN architecture', 900, 0, 0),
(74, 2, 14, 'mcq', 'What is CAPWAP?', '{\"options\":[\"The tunnel protocol between lightweight APs and the WLC\",\"A wireless encryption standard\",\"The 5 GHz channel plan\",\"A kind of SSID\"]}', '{\"correct\":0}', 'CAPWAP carries control messages, and in local mode client data, between each AP and its controller.', 'WLAN architecture', 1000, 0, 0),
(75, 2, 14, 'matching', 'Match each AP mode to what it does.', '{\"left\":[\"Local\",\"FlexConnect\",\"Monitor\",\"Sniffer\"],\"right\":[\"Serves clients and tunnels their traffic to the WLC\",\"Switches client traffic locally at a branch\",\"Only listens, to detect rogue APs\",\"Captures wireless traffic for analysis\"]}', NULL, 'Local is the default. FlexConnect suits branches with a remote WLC. Monitor and Sniffer don’t serve clients.', 'WLAN architecture', 1100, 0, 0),
(76, 2, 14, 'mcq', 'How is an autonomous AP different from a lightweight AP?', '{\"options\":[\"Each autonomous AP is configured on its own\",\"An autonomous AP needs a WLC to work\",\"An autonomous AP can’t broadcast an SSID\",\"An autonomous AP only works on 5 GHz\"]}', '{\"correct\":0}', 'Autonomous APs are standalone. That’s fine for a few APs but painful for fifty.', 'WLAN architecture', 950, 0, 0),
(77, 2, 14, 'mcq', 'What kind of switch port should a lightweight AP in local mode connect to?', '{\"options\":[\"An access port, since client traffic travels inside the CAPWAP tunnel\",\"A trunk carrying every client VLAN\",\"A routed port with no VLAN\",\"A console port\"]}', '{\"correct\":0}', 'In local mode, client traffic is tunnelled to the WLC, so the AP only needs its own management VLAN. FlexConnect APs need a trunk.', 'WLAN architecture', 1200, 0, 0),
(78, 2, 15, 'mcq', 'What is the default port security violation mode?', '{\"options\":[\"Shutdown: the port goes err-disabled\",\"Protect: frames are dropped silently\",\"Restrict: frames are dropped and logged\",\"None: violations are allowed\"]}', '{\"correct\":0}', 'Unless you choose otherwise, a violation error-disables the port.', 'Port security', 900, 0, 0),
(79, 2, 15, 'matching', 'Match each violation mode to what happens.', '{\"left\":[\"Protect\",\"Restrict\",\"Shutdown\"],\"right\":[\"Drops frames from unknown MACs without logging\",\"Drops them, logs and counts the violation\",\"Error-disables the whole port\"]}', NULL, 'Protect and Restrict keep the port up for the allowed MACs; Shutdown takes it down for everyone.', 'Port security', 1000, 0, 0),
(80, 2, 15, 'fill', 'Allow at most 2 MACs: switchport port-security ___ 2. Learn them into the running config: switchport port-security mac-address ___.', '{\"text\":\"Allow at most 2 MACs: switchport port-security ___ 2. Learn them into the running config: switchport port-security mac-address ___.\"}', '{\"blanks\":[[\"maximum\"],[\"sticky\"]]}', '`maximum` sets the limit and `sticky` learns the addresses so you don’t type them in by hand.', 'Port security', 1050, 0, 0),
(81, 2, 15, 'mcq', 'What does 802.1X add to a switch port?', '{\"options\":[\"The device has to authenticate before the port passes its traffic\",\"Faster speeds for authenticated users\",\"A second VLAN for voice\",\"Encryption of all traffic on the port\"]}', '{\"correct\":0}', 'With 802.1X the switch asks the device for credentials and checks them with a RADIUS server before letting it on.', 'Access control', 1100, 0, 0),
(82, 2, 15, 'mcq', 'A port is err-disabled after a port security violation. Once the cause is fixed, how do you bring it back by hand?', '{\"options\":[\"Enter shutdown, then no shutdown on the interface\",\"Reload the switch\",\"Delete the VLAN\",\"Run clear mac address-table\"]}', '{\"correct\":0}', 'Bouncing the interface clears the err-disabled state. `errdisable recovery` can do it automatically after a timer.', 'Port security', 1000, 0, 0),
(83, 2, 16, 'mcq', 'In `show ip route`, what does the code C mean?', '{\"options\":[\"A directly connected network\",\"A static route\",\"A route learned by OSPF\",\"The default route\"]}', '{\"correct\":0}', 'C is a connected network. Its partner L is the router’s own address on that network.', 'Routing tables', 750, 0, 0),
(84, 2, 16, 'matching', 'Match each routing table code to its source.', '{\"left\":[\"L\",\"S\",\"O\",\"D\"],\"right\":[\"The router’s own interface address\",\"A static route\",\"Learned by OSPF\",\"Learned by EIGRP\"]}', NULL, 'D comes from EIGRP’s old name, DUAL. R is RIP.', 'Routing tables', 900, 0, 0),
(85, 2, 16, 'mcq', 'A router has routes to 10.0.0.0/8, 10.1.0.0/16 and 10.1.1.0/24. Which does it use for a packet to 10.1.1.5?', '{\"options\":[\"10.1.1.0/24\",\"10.1.0.0/16\",\"10.0.0.0/8\",\"It load-balances across all three\"]}', '{\"correct\":0}', 'Longest prefix match: the most specific route that contains the address wins.', 'Routing tables', 1000, 0, 0),
(86, 2, 16, 'matching', 'Match each route source to its default administrative distance.', '{\"left\":[\"Connected\",\"Static\",\"EIGRP\",\"OSPF\",\"RIP\"],\"right\":[\"0\",\"1\",\"90\",\"110\",\"120\"]}', NULL, 'Lower AD is more trusted. These five are worth knowing by heart.', 'Administrative distance', 1100, 0, 0),
(87, 2, 16, 'mcq', 'OSPF and RIP both offer a route to 172.16.0.0/16. Which goes in the routing table?', '{\"options\":[\"The OSPF route, because its AD of 110 is lower than RIP’s 120\",\"The RIP route, because it has fewer hops\",\"Both, sharing the traffic\",\"Neither, because they conflict\"]}', '{\"correct\":0}', 'Between different sources, AD decides. Metrics from different protocols can’t be compared.', 'Administrative distance', 1000, 0, 0),
(88, 2, 16, 'mcq', 'What does administrative distance measure?', '{\"options\":[\"How trustworthy a route’s source is; lower is preferred\",\"The number of routers to the destination\",\"The bandwidth of the path\",\"The delay on the path\"]}', '{\"correct\":0}', 'AD ranks sources. Metric ranks routes within one source.', 'Administrative distance', 900, 0, 0),
(89, 2, 16, 'mcq', 'What is the gateway of last resort?', '{\"options\":[\"The default route, used when nothing more specific matches\",\"The router with the highest priority\",\"The first route added to the table\",\"A backup ISP link that is always idle\"]}', '{\"correct\":0}', 'It comes from a default route (0.0.0.0/0). Without one, packets with no matching route are dropped.', 'Routing tables', 850, 0, 0),
(90, 2, 17, 'fill', 'Write the IPv4 default route via 203.0.113.1: ip route ___ ___ 203.0.113.1', '{\"text\":\"Write the IPv4 default route via 203.0.113.1: ip route ___ ___ 203.0.113.1\"}', '{\"blanks\":[[\"0.0.0.0\"],[\"0.0.0.0\"]]}', 'Network 0.0.0.0 with mask 0.0.0.0 matches every destination.', 'Static routing', 900, 0, 0),
(91, 2, 17, 'mcq', 'What is a floating static route?', '{\"options\":[\"A static route with a higher AD, used only if the main route fails\",\"A static route that moves between interfaces\",\"A route learned from a DHCP server\",\"A static route with no next hop\"]}', '{\"correct\":0}', 'Giving it an AD above the main route keeps it out of the table until the main route disappears.', 'Static routing', 1050, 0, 0),
(92, 2, 17, 'mcq', 'In `ip route 192.168.2.0 255.255.255.0 10.0.0.2`, what is 10.0.0.2?', '{\"options\":[\"The next-hop router’s address\",\"The router’s own interface address\",\"The destination host\",\"The subnet mask\"]}', '{\"correct\":0}', 'Packets for 192.168.2.0/24 are sent to the router at 10.0.0.2, which must be reachable from this router.', 'Static routing', 850, 0, 0),
(93, 2, 17, 'mcq', 'Which command adds an IPv6 default route?', '{\"options\":[\"ipv6 route ::/0 2001:db8::1\",\"ip route 0.0.0.0 0.0.0.0 2001:db8::1\",\"ipv6 route ::/128 2001:db8::1\",\"ipv6 route FF00::/8 2001:db8::1\"]}', '{\"correct\":0}', '::/0 is the IPv6 \"match everything\" prefix. ::/128 is a single (unspecified) address, and FF00::/8 is multicast.', 'Static routing', 1000, 0, 0),
(94, 2, 17, 'mcq', 'What is a host route?', '{\"options\":[\"A route to one single address: /32 in IPv4\",\"A route a host learns from its gateway\",\"The default route on a PC\",\"A route to the router’s own loopback only\"]}', '{\"correct\":0}', 'A /32 (or /128 in IPv6) matches exactly one address.', 'Static routing', 950, 0, 0),
(95, 2, 17, 'mcq', 'Which command lets a Cisco router forward IPv6 packets?', '{\"options\":[\"ipv6 unicast-routing\",\"ipv6 enable\",\"ip routing ipv6\",\"ipv6 address autoconfig\"]}', '{\"correct\":0}', 'IPv6 routing is off by default. `ipv6 enable` only turns on link-local addressing on one interface.', 'IPv6 routing', 1050, 0, 0),
(96, 2, 17, 'mcq', 'What is the main downside of static routes?', '{\"options\":[\"They don’t adapt when the network changes, so they have to be updated by hand\",\"They use a lot of CPU\",\"They can’t be used for default routes\",\"They only work with IPv6\"]}', '{\"correct\":0}', 'Static routes cost nothing to run, but a failed link or new subnet means someone has to edit them.', 'Static routing', 850, 0, 0),
(97, 2, 18, 'mcq', 'What kind of routing protocol is OSPF?', '{\"options\":[\"Link-state\",\"Distance-vector\",\"Path-vector\",\"Static\"]}', '{\"correct\":0}', 'Each OSPF router builds a full map of its area and runs the SPF algorithm on it. RIP is distance-vector; BGP is path-vector.', 'OSPF', 800, 0, 0),
(98, 2, 18, 'mcq', 'What metric does OSPF use?', '{\"options\":[\"Cost, based on interface bandwidth\",\"Hop count\",\"Delay only\",\"Administrative distance\"]}', '{\"correct\":0}', 'OSPF cost is the reference bandwidth divided by the interface bandwidth, added up along the path.', 'OSPF', 900, 0, 0),
(99, 2, 18, 'ordering', 'Order how an OSPF router picks its router ID, first choice first.', '{\"items\":[\"The router-id command\",\"The highest IPv4 address on a loopback interface\",\"The highest IPv4 address on an active interface\"]}', NULL, 'Setting it by hand with `router-id` is clearest. Loopbacks never go down, which is why they come next.', 'OSPF', 1100, 0, 0),
(100, 2, 18, 'mcq', 'What are OSPF’s default hello and dead timers on Ethernet?', '{\"options\":[\"10 seconds and 40 seconds\",\"5 seconds and 15 seconds\",\"30 seconds and 120 seconds\",\"60 seconds and 180 seconds\"]}', '{\"correct\":0}', 'Hellos every 10 seconds; a neighbour is declared dead after 40 seconds of silence (four hellos).', 'OSPF', 1000, 0, 0),
(101, 2, 18, 'mcq', 'Which of these must match for two routers to become OSPF neighbours?', '{\"options\":[\"The hello and dead timers\",\"The router IDs\",\"The OSPF process IDs\",\"The interface priorities\"]}', '{\"correct\":0}', 'Timers, area, subnet, authentication and MTU must match. Router IDs must differ, and process IDs are local, so they can be different.', 'OSPF', 1150, 0, 0),
(102, 2, 18, 'mcq', 'How is the DR chosen on an Ethernet segment?', '{\"options\":[\"Highest interface priority, then highest router ID\",\"Lowest IP address on the segment\",\"The first router to boot\",\"The router with the fastest link\"]}', '{\"correct\":0}', 'Priority (default 1) is checked first. Note the election doesn’t preempt: a better router joining later waits its turn.', 'OSPF', 1100, 0, 0),
(103, 2, 18, 'mcq', 'What does an OSPF interface priority of 0 do?', '{\"options\":[\"The router never becomes DR or BDR on that segment\",\"The router always becomes DR\",\"OSPF is turned off on that interface\",\"The router’s routes are ignored\"]}', '{\"correct\":0}', 'Priority 0 takes a router out of the DR/BDR election, while it still forms adjacencies with them.', 'OSPF', 1050, 0, 0),
(104, 2, 18, 'fill', 'In single-area OSPF every interface sits in the backbone: network 10.1.1.0 0.0.0.255 area ___', '{\"text\":\"In single-area OSPF every interface sits in the backbone: network 10.1.1.0 0.0.0.255 area ___\"}', '{\"blanks\":[[\"0\",\"0.0.0.0\"]]}', 'The backbone is area 0, which can also be written 0.0.0.0.', 'OSPF', 900, 0, 0),
(105, 2, 18, 'mcq', 'What is OSPFv3 for?', '{\"options\":[\"Routing IPv6, enabled per interface\",\"Routing IPv4 with encryption\",\"Connecting several areas only\",\"Sending routes to a WLC\"]}', '{\"correct\":0}', 'OSPFv3 carries IPv6 routes. You enable it under each interface with `ipv6 ospf <process> area <area>`.', 'OSPF', 1000, 0, 0),
(106, 2, 19, 'mcq', 'What does a first-hop redundancy protocol give hosts?', '{\"options\":[\"A virtual default gateway that keeps working if a router fails\",\"Two IP addresses each\",\"Faster DNS lookups\",\"A backup DHCP server\"]}', '{\"correct\":0}', 'Routers share a virtual IP. Hosts point at it, so a router failing doesn’t change their settings.', 'First-hop redundancy', 850, 0, 0),
(107, 2, 19, 'matching', 'Match each FHRP to how it works.', '{\"left\":[\"HSRP\",\"VRRP\",\"GLBP\"],\"right\":[\"Cisco: one active router and one standby\",\"Open standard: one master and backups\",\"Cisco: shares the load across several gateways\"]}', NULL, 'HSRP and VRRP have one router doing the work at a time; GLBP spreads hosts across several.', 'First-hop redundancy', 1000, 0, 0),
(108, 2, 19, 'mcq', 'Which router becomes HSRP active?', '{\"options\":[\"The highest priority, then the highest IP address\",\"The lowest priority\",\"The router with the lowest MAC address\",\"Whichever router is closest to the internet\"]}', '{\"correct\":0}', 'Priority defaults to 100; raise it on the router you want active.', 'First-hop redundancy', 1050, 0, 0),
(109, 2, 19, 'mcq', 'What does HSRP preempt do?', '{\"options\":[\"Lets a higher-priority router take back the active role when it returns\",\"Stops the standby router ever taking over\",\"Makes both routers active at once\",\"Changes the virtual IP address\"]}', '{\"correct\":0}', 'Without preempt, the router that took over keeps the role even after the preferred one is back.', 'First-hop redundancy', 1100, 0, 0),
(110, 2, 19, 'mcq', 'With HSRP, what should hosts use as their default gateway?', '{\"options\":[\"The virtual IP address\",\"The active router’s real IP address\",\"The standby router’s real IP address\",\"The switch’s management address\"]}', '{\"correct\":0}', 'The virtual IP moves to whichever router is active, so hosts never need to change it.', 'First-hop redundancy', 900, 0, 0),
(111, 2, 19, 'mcq', 'What is a host’s default gateway for?', '{\"options\":[\"It is where the host sends packets for other networks\",\"It hands out IP addresses\",\"It turns names into IP addresses\",\"It blocks unwanted traffic\"]}', '{\"correct\":0}', 'Traffic for the local subnet goes straight to the destination; anything else goes to the gateway.', 'Default gateway', 750, 0, 0),
(112, 2, 19, 'mcq', 'A PC can ping hosts in its own subnet but nothing beyond it. What is the most likely problem?', '{\"options\":[\"A wrong or missing default gateway\",\"A faulty network cable\",\"A DNS server that is down\",\"A duplicate MAC address\"]}', '{\"correct\":0}', 'Local pings prove the cable and IP settings work. Reaching other networks needs a correct gateway.', 'Default gateway', 950, 0, 0),
(113, 3, 20, 'matching', 'Match each NAT term to what it means.', '{\"left\":[\"Inside local\",\"Inside global\",\"Outside global\"],\"right\":[\"A host’s private address inside the network\",\"The public address that host appears as outside\",\"An outside host’s real public address\"]}', NULL, '\"Inside/outside\" says whose address it is; \"local/global\" says which side of the NAT router you’re looking from.', 'NAT', 1100, 0, 0),
(114, 3, 20, 'mcq', 'How does PAT let many hosts share one public IP address?', '{\"options\":[\"It tells their sessions apart by port number\",\"It gives each host a different public IP\",\"It sends traffic from one host at a time\",\"It uses each host’s MAC address\"]}', '{\"correct\":0}', 'PAT (NAT overload) rewrites source ports too, so replies can be sent back to the right inside host.', 'NAT', 950, 0, 0),
(115, 3, 20, 'ordering', 'Put the four DHCP messages in order.', '{\"items\":[\"Discover\",\"Offer\",\"Request\",\"Acknowledgement\"]}', NULL, 'DORA: the client discovers, a server offers, the client requests that offer, and the server acknowledges it.', 'DHCP', 850, 0, 0),
(116, 3, 20, 'mcq', 'What does `ip helper-address` do on a router interface?', '{\"options\":[\"Relays DHCP broadcasts to a DHCP server on another subnet\",\"Gives the router a second IP address\",\"Points the router at a DNS server\",\"Turns the router into a DHCP server\"]}', '{\"correct\":0}', 'Routers don’t forward broadcasts. The helper address turns the client’s Discover into a unicast to the server.', 'DHCP', 1000, 0, 0),
(117, 3, 20, 'matching', 'Match each DNS record to what it holds.', '{\"left\":[\"A\",\"AAAA\",\"CNAME\",\"MX\"],\"right\":[\"A name’s IPv4 address\",\"A name’s IPv6 address\",\"An alias for another name\",\"The mail server for a domain\"]}', NULL, 'AAAA is \"quad A\" because an IPv6 address is four times as long as IPv4.', 'DNS', 950, 0, 0),
(118, 3, 20, 'mcq', 'Which port do DNS queries normally use?', '{\"options\":[\"UDP 53\",\"UDP 67\",\"TCP 80\",\"UDP 123\"]}', '{\"correct\":0}', 'DNS uses UDP 53, falling back to TCP 53 for large replies. 67 is DHCP, 80 is HTTP, and 123 is NTP.', 'DNS', 850, 0, 0),
(119, 3, 21, 'mcq', 'What does a lower NTP stratum number mean?', '{\"options\":[\"The clock is closer to a reference time source\",\"The clock is less accurate\",\"The device is further from the server\",\"NTP is turned off\"]}', '{\"correct\":0}', 'Stratum 1 sits on a reference clock such as GPS. Each NTP hop away adds one.', 'NTP', 950, 0, 0),
(120, 3, 21, 'mcq', 'What is an SNMP trap?', '{\"options\":[\"A message a device sends to the manager on its own when something happens\",\"A request from the manager for a value\",\"A firewall rule that blocks SNMP\",\"A password for SNMP access\"]}', '{\"correct\":0}', 'Polling asks every so often; traps tell the manager straight away, like \"interface down\".', 'SNMP', 950, 0, 0),
(121, 3, 21, 'mcq', 'Which SNMP version adds authentication and encryption?', '{\"options\":[\"SNMPv3\",\"SNMPv1\",\"SNMPv2c\",\"All of them\"]}', '{\"correct\":0}', 'v1 and v2c rely on a community string sent in clear text. Use v3 wherever you can.', 'SNMP', 900, 0, 0),
(122, 3, 21, 'mcq', 'Which QoS tool gives voice traffic strict priority on a busy link?', '{\"options\":[\"Low Latency Queuing (LLQ)\",\"Weighted random early detection\",\"Traffic shaping\",\"First in, first out\"]}', '{\"correct\":0}', 'LLQ adds a strict priority queue to class-based queuing, so voice always goes first, up to a set limit.', 'QoS', 1150, 0, 0),
(123, 3, 21, 'mcq', 'How does traceroute find the routers along a path?', '{\"options\":[\"It sends packets with rising TTLs; each router that drops one replies with ICMP time exceeded\",\"It asks each router for its routing table\",\"It reads the path from DNS\",\"It pings every address in the subnet\"]}', '{\"correct\":0}', 'TTL 1 dies at the first router, TTL 2 at the second, and so on. Each one reveals itself in the time exceeded reply.', 'ICMP', 1050, 0, 0),
(124, 3, 21, 'matching', 'Match each ICMP message to when you see it.', '{\"left\":[\"Echo request and reply\",\"Destination unreachable\",\"Time exceeded\"],\"right\":[\"When you run ping\",\"There is no route, or the port is closed\",\"A packet’s TTL reached zero\"]}', NULL, 'These three explain most of what ping and traceroute show you.', 'ICMP', 900, 0, 0),
(125, 3, 22, 'matching', 'Match each security term to its meaning.', '{\"left\":[\"Vulnerability\",\"Threat\",\"Exploit\",\"Mitigation\"],\"right\":[\"A weakness that could be used\",\"A danger that could use a weakness\",\"An actual way to take advantage of a weakness\",\"Something done to reduce the risk\"]}', NULL, 'A threat needs a vulnerability; an exploit is the tool; mitigation closes the gap or limits the damage.', 'Security concepts', 950, 0, 0),
(126, 3, 22, 'mcq', 'How is a DDoS attack different from a plain DoS attack?', '{\"options\":[\"It comes from many compromised machines at once\",\"It only targets DNS servers\",\"It steals passwords instead of blocking service\",\"It needs physical access to the network\"]}', '{\"correct\":0}', 'Distributed attacks use botnets, so blocking one source address doesn’t stop them.', 'Security threats', 850, 0, 0),
(127, 3, 22, 'mcq', 'Which command protects privileged EXEC mode with a strongly hashed password?', '{\"options\":[\"enable secret\",\"enable password\",\"service password-encryption\",\"login local\"]}', '{\"correct\":0}', '`enable secret` stores a strong hash. `service password-encryption` only applies weak, easily reversed type 7 encoding.', 'Device passwords', 900, 0, 0),
(128, 3, 22, 'matching', 'Match each part of AAA to the question it answers.', '{\"left\":[\"Authentication\",\"Authorisation\",\"Accounting\"],\"right\":[\"Who are you?\",\"What are you allowed to do?\",\"What did you do?\"]}', NULL, 'Logging in is authentication, permissions are authorisation, and the audit trail is accounting.', 'AAA', 850, 0, 0),
(129, 3, 22, 'mcq', 'What is true of TACACS+ compared with RADIUS?', '{\"options\":[\"TACACS+ encrypts the whole message and keeps the three AAA functions separate\",\"TACACS+ encrypts only the password\",\"TACACS+ is an open standard and RADIUS is Cisco’s\",\"TACACS+ uses UDP and RADIUS uses TCP\"]}', '{\"correct\":0}', 'TACACS+ (Cisco, TCP 49) suits device administration. RADIUS (open standard, UDP) encrypts only the password and is common for network access.', 'AAA', 1200, 0, 0),
(130, 3, 22, 'mcq', 'What does a site-to-site IPsec VPN do?', '{\"options\":[\"Connects two whole networks through an encrypted tunnel between gateways\",\"Lets one remote user reach the office\",\"Speeds up traffic between sites\",\"Replaces the need for routing\"]}', '{\"correct\":0}', 'The two gateways encrypt traffic between them, so hosts at each site need no VPN software. Remote-access VPNs are per user.', 'VPNs', 950, 0, 0),
(131, 3, 23, 'mcq', 'What is at the end of every ACL, even though you can’t see it?', '{\"options\":[\"An implicit deny any\",\"An implicit permit any\",\"A log of every packet\",\"Nothing\"]}', '{\"correct\":0}', 'Anything that matches no line is denied. An ACL with only deny lines blocks all traffic.', 'ACLs', 850, 0, 0),
(132, 3, 23, 'mcq', 'What can a standard ACL match on?', '{\"options\":[\"The source IP address only\",\"Source and destination IP addresses\",\"The destination port only\",\"The source MAC address\"]}', '{\"correct\":0}', 'Standard ACLs see only the source address. Extended ACLs add destination, protocol and ports.', 'ACLs', 900, 0, 0),
(133, 3, 23, 'mcq', 'Where should you place an extended ACL?', '{\"options\":[\"As close to the source as possible\",\"As close to the destination as possible\",\"On the ISP’s router\",\"On every interface in the network\"]}', '{\"correct\":0}', 'An extended ACL is precise enough to drop unwanted traffic early. A standard ACL goes near the destination so it doesn’t block too much.', 'ACLs', 1050, 0, 0),
(134, 3, 23, 'fill', 'The wildcard mask for 192.168.1.0/24 is ___.', '{\"text\":\"The wildcard mask for 192.168.1.0/24 is ___.\"}', '{\"blanks\":[[\"0.0.0.255\"]]}', 'A wildcard mask is the inverse of the subnet mask: 255.255.255.0 becomes 0.0.0.255.', 'ACLs', 1000, 0, 0),
(135, 3, 23, 'mcq', 'What does `access-list 101 deny tcp any host 10.1.1.10 eq 23` block?', '{\"options\":[\"Telnet to 10.1.1.10 from anywhere\",\"All traffic from 10.1.1.10\",\"Web traffic to 10.1.1.10\",\"SSH to every host\"]}', '{\"correct\":0}', 'TCP port 23 is Telnet, and the destination is the single host 10.1.1.10. Remember to add a permit line after it, or the implicit deny blocks everything else.', 'ACLs', 1100, 0, 0),
(136, 3, 23, 'mcq', 'What does a stateful firewall do that a basic ACL doesn’t?', '{\"options\":[\"It tracks connections and lets return traffic back in for sessions started inside\",\"It filters on source IP addresses\",\"It works at Layer 2 only\",\"It assigns IP addresses\"]}', '{\"correct\":0}', 'A stateless ACL needs rules for both directions. A stateful firewall remembers the session and allows the replies.', 'Firewalls', 1000, 0, 0);
INSERT INTO `questions` (`id`, `world_id`, `level_id`, `type`, `prompt`, `payload`, `answer`, `explanation`, `topic`, `rating`, `answered`, `archived`) VALUES
(137, 3, 24, 'mcq', 'With DHCP snooping, which switch ports should be trusted?', '{\"options\":[\"Only ports toward the real DHCP server\",\"Every access port\",\"Every port, by default\",\"Only ports with IP phones\"]}', '{\"correct\":0}', 'DHCP offers arriving on untrusted ports are dropped, which stops rogue DHCP servers.', 'DHCP snooping', 1050, 0, 0),
(138, 3, 24, 'mcq', 'What does Dynamic ARP Inspection check ARP messages against?', '{\"options\":[\"The DHCP snooping binding table\",\"The routing table\",\"The MAC address table\",\"The DNS cache\"]}', '{\"correct\":0}', 'DAI uses the IP-to-MAC bindings DHCP snooping recorded, and drops ARP messages that don’t match.', 'Layer 2 security', 1150, 0, 0),
(139, 3, 24, 'matching', 'Match each wireless security option to what it is.', '{\"left\":[\"WEP\",\"WPA2\",\"WPA3\",\"Enterprise mode\"],\"right\":[\"Old and broken: never use it\",\"AES encryption with CCMP\",\"Uses SAE instead of the old pre-shared key handshake\",\"Each user logs in through 802.1X and RADIUS\"]}', NULL, 'WPA3’s SAE stops attackers guessing passwords offline from a captured handshake.', 'Wireless security', 1050, 0, 0),
(140, 3, 24, 'mcq', 'How does WPA2-Personal differ from WPA2-Enterprise?', '{\"options\":[\"Personal uses one shared passphrase; Enterprise gives each user their own login\",\"Personal is encrypted and Enterprise is not\",\"Personal only works on 2.4 GHz\",\"Enterprise needs no server\"]}', '{\"correct\":0}', 'Enterprise checks each user with 802.1X against a RADIUS server, so one leaked password doesn’t open the network to everyone.', 'Wireless security', 950, 0, 0),
(141, 3, 24, 'mcq', 'An attacker fills a switch’s MAC address table with fake addresses. Which feature stops this?', '{\"options\":[\"Port security\",\"Spanning Tree\",\"EtherChannel\",\"HSRP\"]}', '{\"correct\":0}', 'With a full table the switch floods every frame, so the attacker sees everything. Port security caps the MACs per port.', 'Layer 2 security', 950, 0, 0),
(142, 3, 24, 'mcq', 'Which step helps prevent VLAN hopping?', '{\"options\":[\"Turn off trunk negotiation with switchport nonegotiate on access ports\",\"Put every port in VLAN 1\",\"Enable PortFast on trunks\",\"Use a crossover cable\"]}', '{\"correct\":0}', 'Hard-code access ports, disable DTP, and move the native VLAN to an unused VLAN.', 'Layer 2 security', 1150, 0, 0),
(143, 3, 25, 'matching', 'Match each plane to what it does.', '{\"left\":[\"Data plane\",\"Control plane\",\"Management plane\"],\"right\":[\"Forwards the actual packets and frames\",\"Decides where traffic should go\",\"How admins reach and configure the device\"]}', NULL, 'SDN centralises much of the control plane in a controller, while devices keep forwarding in the data plane.', 'SDN', 1000, 0, 0),
(144, 3, 25, 'mcq', 'In SDN, what does the northbound API connect?', '{\"options\":[\"The controller and the apps or scripts that use it\",\"The controller and the network devices\",\"Two switches in the same rack\",\"A host and its default gateway\"]}', '{\"correct\":0}', 'Northbound faces your apps (usually REST); southbound faces the devices (NETCONF, OpenFlow and others).', 'SDN', 1100, 0, 0),
(145, 3, 25, 'matching', 'Match each HTTP method to the action it performs in a REST API.', '{\"left\":[\"GET\",\"POST\",\"PUT\",\"DELETE\"],\"right\":[\"Read\",\"Create\",\"Update or replace\",\"Delete\"]}', NULL, 'These map to CRUD: create, read, update, delete.', 'REST APIs', 950, 0, 0),
(146, 3, 25, 'mcq', 'A REST call returns status 404. What does that mean?', '{\"options\":[\"The resource wasn’t found\",\"The request worked\",\"You aren’t authenticated\",\"The server had an internal error\"]}', '{\"correct\":0}', '2xx means success, 4xx a problem with the request (401 not authenticated, 404 not found), and 5xx a problem on the server.', 'REST APIs', 900, 0, 0),
(147, 3, 26, 'mcq', 'In the JSON {\"interface\": \"Gi0/1\", \"enabled\": true, \"vlans\": [10, 20]}, what is the value of \"vlans\"?', '{\"options\":[\"An array (a list)\",\"An object\",\"A string\",\"A boolean\"]}', '{\"correct\":0}', 'Square brackets hold an array. Curly braces would make it an object.', 'JSON', 850, 0, 0),
(148, 3, 26, 'mcq', 'Which of these is valid JSON?', '{\"options\":[\"{\\\"hostname\\\": \\\"R1\\\", \\\"mtu\\\": 1500}\",\"{\'hostname\': \'R1\'}\",\"{hostname: \\\"R1\\\"}\",\"{\\\"hostname\\\": \\\"R1\\\",}\"]}', '{\"correct\":0}', 'JSON needs double-quoted keys and strings and allows no trailing comma.', 'JSON', 1000, 0, 0),
(149, 3, 26, 'mcq', 'In {\"device\": {\"name\": \"SW1\", \"ports\": [{\"id\": 1, \"status\": \"up\"}, {\"id\": 2, \"status\": \"down\"}]}}, what is the status of port 2?', '{\"options\":[\"down\",\"up\",\"2\",\"SW1\"]}', '{\"correct\":0}', 'Follow the path: device, then ports, then the item whose id is 2, then status.', 'JSON', 1100, 0, 0),
(150, 3, 26, 'mcq', 'How does YAML show structure?', '{\"options\":[\"With indentation and key: value pairs\",\"With curly braces and square brackets only\",\"With XML tags\",\"With commas at the end of every line\"]}', '{\"correct\":0}', 'YAML relies on indentation (spaces, not tabs), so a misaligned line changes the meaning.', 'YAML', 900, 0, 0),
(151, 3, 27, 'matching', 'Match each tool to how it works.', '{\"left\":[\"Ansible\",\"Puppet\",\"Chef\"],\"right\":[\"Agentless; pushes over SSH with YAML playbooks\",\"Agent-based; manifests in its own language\",\"Agent-based; recipes and cookbooks in Ruby\"]}', NULL, 'Ansible needs nothing installed on devices, which is why it’s popular for network gear.', 'Configuration management', 1050, 0, 0),
(152, 3, 27, 'mcq', 'Why use a configuration management tool for network devices?', '{\"options\":[\"To apply consistent configurations to many devices automatically\",\"To make each device faster\",\"To replace routing protocols\",\"To encrypt traffic between devices\"]}', '{\"correct\":0}', 'You describe the desired state once, and the tool applies it everywhere the same way.', 'Configuration management', 850, 0, 0),
(153, 3, 27, 'mcq', 'What is configuration drift?', '{\"options\":[\"Devices slowly differing from the standard configuration through manual changes\",\"A routing loop between two routers\",\"A clock that runs fast without NTP\",\"Wireless clients roaming between APs\"]}', '{\"correct\":0}', 'Small manual fixes add up. Re-applying the standard configuration brings devices back in line.', 'Configuration management', 950, 0, 0),
(154, 3, 27, 'mcq', 'What does it mean for an automation task to be idempotent?', '{\"options\":[\"Running it again changes nothing if the device is already correct\",\"It runs on only one device at a time\",\"It must be run by an administrator\",\"It deletes the old configuration first\"]}', '{\"correct\":0}', 'Idempotent tasks are safe to repeat, so you can run the same playbook every day to enforce the standard.', 'Configuration management', 1100, 0, 0);

-- --------------------------------------------------------

--
-- Table structure for table `raid_contributions`
--

CREATE TABLE `raid_contributions` (
  `guild_id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `week_start` date NOT NULL,
  `world_id` int(10) UNSIGNED NOT NULL,
  `correct` int(10) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `raid_rewards`
--

CREATE TABLE `raid_rewards` (
  `guild_id` int(10) UNSIGNED NOT NULL,
  `challenge_id` int(10) UNSIGNED NOT NULL,
  `rewarded_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `shop_items`
--

CREATE TABLE `shop_items` (
  `id` int(10) UNSIGNED NOT NULL,
  `item_code` varchar(32) NOT NULL,
  `quantity` smallint(5) UNSIGNED NOT NULL DEFAULT 1,
  `price` bigint(20) UNSIGNED NOT NULL,
  `unlock_level` smallint(5) UNSIGNED NOT NULL DEFAULT 1,
  `unlock_world` tinyint(3) UNSIGNED DEFAULT NULL,
  `sort_order` smallint(6) NOT NULL DEFAULT 0,
  `seller` varchar(40) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `shop_items`
--

INSERT INTO `shop_items` (`id`, `item_code`, `quantity`, `price`, `unlock_level`, `unlock_world`, `sort_order`, `seller`) VALUES
(1, 'copper', 3, 500, 1, NULL, 10, NULL),
(2, 'home_router', 1, 4000, 1, NULL, 20, NULL),
(3, 'console', 1, 1200, 2, NULL, 30, NULL),
(4, 'crossover', 2, 800, 2, NULL, 35, NULL),
(5, 'pc', 1, 60000, 3, NULL, 40, NULL),
(6, 'fiber', 3, 10000, 4, NULL, 50, NULL),
(7, 'switch8', 1, 600000, 4, NULL, 60, NULL),
(8, 'router', 1, 8000000, 5, NULL, 70, NULL),
(9, 'server', 1, 120000000, 6, NULL, 80, NULL),
(10, 'firewall', 1, 1000000, 4, NULL, 75, NULL),
(11, 'desk_kit', 1, 80000, 3, NULL, 200, NULL),
(12, 'server_rack', 1, 2500000, 5, NULL, 210, NULL),
(13, 'gpu_card_budget', 1, 40000000, 6, NULL, 300, 'ByteBay'),
(14, 'gpu_card_std', 1, 55000000, 6, NULL, 301, 'Northwind Components'),
(15, 'gpu_card_pro', 1, 75000000, 6, NULL, 302, 'Apex Silicon'),
(16, 'gpu_rig_budget', 1, 700000000, 7, NULL, 310, 'ByteBay'),
(17, 'gpu_rig_std', 1, 1000000000, 7, NULL, 311, 'Northwind Components'),
(18, 'gpu_rig_pro', 1, 1400000000, 7, NULL, 312, 'Apex Silicon'),
(26, 'laptop', 1, 3000, 1, NULL, 5, NULL),
(27, 'datatech', 1, 999000000000, 1, NULL, 999, NULL),
(28, 'r2620xm', 1, 150000, 3, NULL, 400, NULL),
(29, 'r2621xm', 1, 220000, 3, NULL, 405, NULL),
(30, 'r1841', 1, 400000, 4, NULL, 410, NULL),
(31, 'pt_router', 1, 900000, 4, NULL, 415, NULL),
(32, 'r2811', 1, 2500000, 5, NULL, 420, NULL),
(33, 'r1941', 1, 4000000, 5, NULL, 425, NULL),
(34, 'r4321', 1, 6000000, 5, NULL, 430, NULL),
(35, 'r2901', 1, 7000000, 6, NULL, 435, NULL),
(36, 'r2911', 1, 9000000, 6, NULL, 440, NULL),
(37, 'r8200', 1, 150000000, 8, NULL, 445, NULL),
(38, 'pt_hub', 1, 1500, 1, NULL, 450, NULL),
(39, 'pt_switch', 1, 40000, 3, NULL, 455, NULL),
(40, 'sw2950', 1, 120000, 3, NULL, 460, NULL),
(41, 'sw3560', 1, 6000000, 6, NULL, 465, NULL),
(42, 'sw3650', 1, 30000000, 7, NULL, 470, NULL),
(43, 'ap_pt', 1, 6000, 2, NULL, 475, NULL),
(44, 'lap_pt', 1, 1500000, 6, NULL, 480, NULL),
(45, 'wlc_pt', 1, 4000000, 6, NULL, 485, NULL),
(46, 'dsl_modem', 1, 2000, 1, NULL, 490, NULL),
(47, 'cable_modem', 1, 12000, 2, NULL, 495, NULL),
(48, 'asa5505', 1, 150000, 3, NULL, 500, NULL),
(49, 'net_ctrl', 1, 80000000, 8, NULL, 505, NULL),
(50, 'smartphone', 1, 2500, 2, NULL, 510, NULL),
(51, 'tablet', 1, 9000, 3, NULL, 515, NULL),
(52, 'printer', 1, 5000, 2, NULL, 520, NULL),
(53, 'smart_tv', 1, 25000, 3, NULL, 525, NULL),
(54, 'ip_phone', 1, 90000, 4, NULL, 530, NULL),
(55, 'srv_dhcp', 1, 90000000, 6, NULL, 535, NULL),
(56, 'srv_dns', 1, 100000000, 6, NULL, 540, NULL),
(57, 'srv_email', 1, 110000000, 6, NULL, 545, NULL),
(58, 'srv_file', 1, 130000000, 7, NULL, 550, NULL),
(59, 'srv_db', 1, 160000000, 7, NULL, 555, NULL),
(60, 'iot_light', 1, 1500, 2, NULL, 560, NULL),
(61, 'iot_plug', 1, 4000, 3, NULL, 565, NULL),
(62, 'iot_thermo', 1, 20000, 4, NULL, 570, NULL),
(63, 'iot_camera', 1, 60000, 4, NULL, 575, NULL),
(64, 'iot_waste', 1, 250000, 5, NULL, 580, NULL),
(65, 'iot_env', 1, 300000, 5, NULL, 585, NULL),
(66, 'iot_parking', 1, 350000, 5, NULL, 590, NULL),
(67, 'iot_street', 1, 3000000, 6, NULL, 595, NULL),
(68, 'iot_traffic', 1, 5000000, 6, NULL, 600, NULL),
(69, 'iot_plc', 1, 60000000, 7, NULL, 605, NULL),
(70, 'pdu', 1, 20000, 4, NULL, 700, NULL),
(71, 'patch_panel', 1, 15000, 4, NULL, 705, NULL),
(72, 'blanking', 1, 2000, 4, NULL, 710, NULL),
(73, 'cable_mgmt', 1, 8000, 4, NULL, 715, NULL),
(74, 'kvm', 1, 300000, 5, NULL, 720, NULL),
(75, 'ups', 1, 500000, 5, NULL, 725, NULL),
(76, 'load_balancer', 1, 12000000, 6, NULL, 730, NULL),
(77, 'nas', 1, 50000000, 6, NULL, 735, NULL),
(78, 'san', 1, 250000000, 8, NULL, 740, NULL),
(79, 'wpc300n', 1, 1000, 2, NULL, 800, NULL),
(80, 'wmp300n', 1, 2000, 3, NULL, 805, NULL),
(81, 'nm_1cfe', 1, 30000, 3, NULL, 810, NULL),
(82, 'nm_1ffe', 1, 60000, 4, NULL, 815, NULL),
(83, 'nm_1cge', 1, 150000, 4, NULL, 820, NULL),
(84, 'nm_1fge', 1, 300000, 5, NULL, 825, NULL),
(85, 'hwic_ap', 1, 800000, 5, NULL, 830, NULL),
(86, 'desk_fan', 1, 2000, 1, NULL, 800, NULL),
(87, 'portable_ac', 1, 60000, 3, NULL, 805, NULL),
(88, 'inrow_cooler', 1, 3000000, 5, NULL, 810, NULL),
(89, 'crac', 1, 25000000, 6, NULL, 815, NULL),
(90, 'gen_portable', 1, 40000, 2, NULL, 820, NULL),
(91, 'gen_diesel', 1, 6000000, 5, NULL, 825, NULL),
(92, 'gen_turbine', 1, 400000000, 8, NULL, 830, NULL),
(93, 'led_lighting', 1, 25000, 2, NULL, 840, NULL),
(94, 'smart_strips', 1, 150000, 3, NULL, 845, NULL),
(95, 'insulation', 1, 400000, 3, NULL, 850, NULL),
(96, 'solar_roof', 1, 3000000, 5, NULL, 855, NULL),
(97, 'plat_psu', 1, 20000000, 6, NULL, 860, NULL),
(98, 'aisle_contain', 1, 80000000, 7, NULL, 865, NULL),
(99, 'free_air', 1, 300000000, 8, NULL, 870, NULL),
(100, 'work_laptop', 1, 15000, 2, NULL, 15, NULL);

-- --------------------------------------------------------

--
-- Table structure for table `staff`
--

CREATE TABLE `staff` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `name` varchar(60) NOT NULL,
  `role` enum('earner','security','technician','admin') NOT NULL,
  `level` tinyint(3) UNSIGNED NOT NULL,
  `salary_pct` tinyint(3) UNSIGNED NOT NULL,
  `location` varchar(16) NOT NULL,
  `resume` text NOT NULL,
  `hired_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `staff_candidates`
--

CREATE TABLE `staff_candidates` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `name` varchar(60) NOT NULL,
  `role` enum('earner','security','technician','admin') NOT NULL,
  `level` tinyint(3) UNSIGNED NOT NULL,
  `salary_pct` tinyint(3) UNSIGNED NOT NULL,
  `resume` text NOT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `users`
--

CREATE TABLE `users` (
  `id` int(10) UNSIGNED NOT NULL,
  `username` varchar(32) NOT NULL,
  `email` varchar(190) DEFAULT NULL,
  `display_name` varchar(40) DEFAULT NULL,
  `avatar` varchar(16) NOT NULL DEFAULT 'cyan',
  `password_hash` varchar(255) NOT NULL,
  `role` enum('student','lecturer','admin') NOT NULL DEFAULT 'student',
  `active` tinyint(1) NOT NULL DEFAULT 1,
  `credits` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `xp` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `level` smallint(5) UNSIGNED NOT NULL DEFAULT 1,
  `location` varchar(16) NOT NULL DEFAULT 'garage',
  `pos_x` smallint(6) NOT NULL DEFAULT 6,
  `pos_y` smallint(6) NOT NULL DEFAULT 6,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `next_attack_at` datetime DEFAULT NULL,
  `income_at` datetime DEFAULT NULL,
  `last_login_at` datetime DEFAULT NULL,
  `tutorial_step` smallint(5) UNSIGNED NOT NULL DEFAULT 0,
  `tutorial_done` tinyint(1) NOT NULL DEFAULT 0,
  `next_event_at` datetime DEFAULT NULL,
  `game_ended_at` datetime DEFAULT NULL,
  `map_version` tinyint(3) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `users`
--

INSERT INTO `users` (`id`, `username`, `email`, `display_name`, `avatar`, `password_hash`, `role`, `active`, `credits`, `xp`, `level`, `location`, `pos_x`, `pos_y`, `created_at`, `next_attack_at`, `income_at`, `last_login_at`, `tutorial_step`, `tutorial_done`, `next_event_at`, `game_ended_at`, `map_version`) VALUES
(1, 'admin', 'admin@gmail.com', NULL, 'cyan', '$2y$10$nZSxB9uJscd/7qi6Q4Yf1OLbPlFNxRw21VMfhtO.9Lv.uG.gHinHG', 'lecturer', 1, 5000, 0, 1, 'garage', 6, 6, '2026-12-01 06:57:26', NULL, NULL, '2026-12-01 15:00:14', 0, 0, NULL, NULL, 4),
(2, 'student', 'student@gmail.com', NULL, 'cyan', '$2y$10$4u/fK/.5op/Q9RnRJsEYHuScmUI0UOTcyD0buiEKpQNWMbFKnMQ1C', 'student', 1, 5000, 0, 1, 'garage', 6, 6, '2026-12-01 06:58:30', NULL, '2026-12-01 14:58:32', NULL, 0, 0, NULL, NULL, 4);

-- --------------------------------------------------------

--
-- Table structure for table `user_badges`
--

CREATE TABLE `user_badges` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `badge` varchar(24) NOT NULL,
  `earned_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `user_buffs`
--

CREATE TABLE `user_buffs` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `kind` varchar(24) NOT NULL,
  `pct` smallint(5) UNSIGNED NOT NULL,
  `expires_at` datetime NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `user_facility`
--

CREATE TABLE `user_facility` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `location` varchar(16) NOT NULL,
  `item_code` varchar(32) NOT NULL,
  `added_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `user_furniture`
--

CREATE TABLE `user_furniture` (
  `id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `item_code` varchar(32) NOT NULL,
  `location` varchar(16) NOT NULL,
  `tile_x` smallint(6) NOT NULL,
  `tile_y` smallint(6) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `user_locations`
--

CREATE TABLE `user_locations` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `location` varchar(16) NOT NULL,
  `leased_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `user_seen`
--

CREATE TABLE `user_seen` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `flag` varchar(48) NOT NULL,
  `seen_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `user_wishlist`
--

CREATE TABLE `user_wishlist` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `item_code` varchar(32) NOT NULL,
  `added_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `weekly_challenges`
--

CREATE TABLE `weekly_challenges` (
  `id` int(10) UNSIGNED NOT NULL,
  `week_start` date NOT NULL,
  `title` varchar(80) NOT NULL,
  `description` varchar(255) NOT NULL,
  `world_id` int(10) UNSIGNED DEFAULT NULL,
  `target` smallint(5) UNSIGNED NOT NULL,
  `reward_xp` smallint(5) UNSIGNED NOT NULL DEFAULT 0,
  `created_by` int(10) UNSIGNED DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `worlds`
--

CREATE TABLE `worlds` (
  `id` int(10) UNSIGNED NOT NULL,
  `number` tinyint(3) UNSIGNED NOT NULL,
  `title` varchar(80) NOT NULL,
  `summary` varchar(255) NOT NULL,
  `ccna_modules` varchar(80) NOT NULL,
  `exam_questions` tinyint(3) UNSIGNED NOT NULL DEFAULT 10,
  `exam_minutes` tinyint(3) UNSIGNED NOT NULL DEFAULT 10,
  `exam_pass_pct` tinyint(3) UNSIGNED NOT NULL DEFAULT 70,
  `archived` tinyint(1) NOT NULL DEFAULT 0,
  `requires_location` varchar(16) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `worlds`
--

INSERT INTO `worlds` (`id`, `number`, `title`, `summary`, `ccna_modules`, `exam_questions`, `exam_minutes`, `exam_pass_pct`, `archived`, `requires_location`) VALUES
(1, 0, 'Garage', 'Homelab basics: what a network is made of, the OSI model, Ethernet and cabling, IPv4 and IPv6, wireless and the cloud.', 'Network Fundamentals', 15, 15, 70, 0, NULL),
(2, 1, 'Office', 'Run a real office network: VLANs, Spanning Tree, wireless, port security, routing, OSPF and gateway redundancy.', 'Network Access, IP Connectivity', 20, 20, 70, 0, 'office'),
(3, 2, 'Datacentre', 'Keep a datacentre running and safe: NAT, DHCP, DNS and other services, security and ACLs, and network automation.', 'IP Services, Security, Automation', 20, 20, 70, 0, 'datacentre');

-- --------------------------------------------------------

--
-- Table structure for table `world_progress`
--

CREATE TABLE `world_progress` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `world_id` int(10) UNSIGNED NOT NULL,
  `rating` smallint(6) NOT NULL DEFAULT 800,
  `answered` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `exam_best` tinyint(3) UNSIGNED DEFAULT NULL,
  `mastered_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Indexes for dumped tables
--

--
-- Indexes for table `admin_log`
--
ALTER TABLE `admin_log`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`,`created_at`),
  ADD KEY `admin_id` (`admin_id`);

--
-- Indexes for table `attacks`
--
ALTER TABLE `attacks`
  ADD PRIMARY KEY (`id`),
  ADD KEY `k_user` (`user_id`,`id`),
  ADD KEY `scenario_id` (`scenario_id`);

--
-- Indexes for table `attack_scenarios`
--
ALTER TABLE `attack_scenarios`
  ADD PRIMARY KEY (`id`),
  ADD KEY `type_code` (`type_code`);

--
-- Indexes for table `attack_types`
--
ALTER TABLE `attack_types`
  ADD PRIMARY KEY (`code`);

--
-- Indexes for table `attempts`
--
ALTER TABLE `attempts`
  ADD PRIMARY KEY (`id`),
  ADD KEY `k_user` (`user_id`,`created_at`),
  ADD KEY `k_question` (`question_id`);

--
-- Indexes for table `audit_queue`
--
ALTER TABLE `audit_queue`
  ADD PRIMARY KEY (`user_id`,`question_id`),
  ADD KEY `k_due` (`user_id`,`due_on`),
  ADD KEY `question_id` (`question_id`);

--
-- Indexes for table `badges`
--
ALTER TABLE `badges`
  ADD PRIMARY KEY (`code`);

--
-- Indexes for table `cables`
--
ALTER TABLE `cables`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_a` (`a_device_id`,`a_port`),
  ADD UNIQUE KEY `uq_b` (`b_device_id`,`b_port`),
  ADD KEY `user_id` (`user_id`),
  ADD KEY `cable_code` (`cable_code`);

--
-- Indexes for table `characters`
--
ALTER TABLE `characters`
  ADD PRIMARY KEY (`code`);

--
-- Indexes for table `company_history`
--
ALTER TABLE `company_history`
  ADD PRIMARY KEY (`user_id`,`at`);

--
-- Indexes for table `devices`
--
ALTER TABLE `devices`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_label` (`user_id`,`label`),
  ADD KEY `item_code` (`item_code`);

--
-- Indexes for table `event_log`
--
ALTER TABLE `event_log`
  ADD PRIMARY KEY (`id`),
  ADD KEY `k_user` (`user_id`,`id`);

--
-- Indexes for table `friends`
--
ALTER TABLE `friends`
  ADD PRIMARY KEY (`user_id`,`friend_id`),
  ADD KEY `friend_id` (`friend_id`);

--
-- Indexes for table `game_config`
--
ALTER TABLE `game_config`
  ADD PRIMARY KEY (`name`);

--
-- Indexes for table `game_events`
--
ALTER TABLE `game_events`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`,`status`);

--
-- Indexes for table `gpu_purchases`
--
ALTER TABLE `gpu_purchases`
  ADD PRIMARY KEY (`user_id`,`shop_id`,`window`);

--
-- Indexes for table `guilds`
--
ALTER TABLE `guilds`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `name` (`name`),
  ADD UNIQUE KEY `tag` (`tag`);

--
-- Indexes for table `guild_feed`
--
ALTER TABLE `guild_feed`
  ADD PRIMARY KEY (`id`),
  ADD KEY `k_guild` (`guild_id`,`id`),
  ADD KEY `user_id` (`user_id`);

--
-- Indexes for table `guild_goals`
--
ALTER TABLE `guild_goals`
  ADD PRIMARY KEY (`guild_id`,`week_start`);

--
-- Indexes for table `guild_members`
--
ALTER TABLE `guild_members`
  ADD PRIMARY KEY (`user_id`),
  ADD KEY `k_guild` (`guild_id`);

--
-- Indexes for table `inventory`
--
ALTER TABLE `inventory`
  ADD PRIMARY KEY (`user_id`,`item_code`),
  ADD KEY `item_code` (`item_code`);

--
-- Indexes for table `item_types`
--
ALTER TABLE `item_types`
  ADD PRIMARY KEY (`code`);

--
-- Indexes for table `levels`
--
ALTER TABLE `levels`
  ADD PRIMARY KEY (`id`),
  ADD KEY `world_id` (`world_id`);

--
-- Indexes for table `level_progress`
--
ALTER TABLE `level_progress`
  ADD PRIMARY KEY (`user_id`,`level_id`),
  ADD KEY `level_id` (`level_id`);

--
-- Indexes for table `login_failures`
--
ALTER TABLE `login_failures`
  ADD PRIMARY KEY (`id`),
  ADD KEY `username` (`username`,`created_at`),
  ADD KEY `ip` (`ip`,`created_at`);

--
-- Indexes for table `messages`
--
ALTER TABLE `messages`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`,`created_at`);

--
-- Indexes for table `mock_exams`
--
ALTER TABLE `mock_exams`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`,`created_at`);

--
-- Indexes for table `music_tracks`
--
ALTER TABLE `music_tracks`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `synth_key` (`synth_key`);

--
-- Indexes for table `objectives`
--
ALTER TABLE `objectives`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `password_resets`
--
ALTER TABLE `password_resets`
  ADD PRIMARY KEY (`token_hash`),
  ADD KEY `user_id` (`user_id`,`created_at`);

--
-- Indexes for table `progress`
--
ALTER TABLE `progress`
  ADD PRIMARY KEY (`user_id`,`objective_id`),
  ADD KEY `objective_id` (`objective_id`);

--
-- Indexes for table `questions`
--
ALTER TABLE `questions`
  ADD PRIMARY KEY (`id`),
  ADD KEY `k_level` (`level_id`),
  ADD KEY `world_id` (`world_id`);

--
-- Indexes for table `raid_contributions`
--
ALTER TABLE `raid_contributions`
  ADD PRIMARY KEY (`guild_id`,`user_id`,`week_start`,`world_id`),
  ADD KEY `k_week` (`week_start`,`guild_id`),
  ADD KEY `user_id` (`user_id`);

--
-- Indexes for table `raid_rewards`
--
ALTER TABLE `raid_rewards`
  ADD PRIMARY KEY (`guild_id`,`challenge_id`),
  ADD KEY `challenge_id` (`challenge_id`);

--
-- Indexes for table `shop_items`
--
ALTER TABLE `shop_items`
  ADD PRIMARY KEY (`id`),
  ADD KEY `item_code` (`item_code`);

--
-- Indexes for table `staff`
--
ALTER TABLE `staff`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`,`location`);

--
-- Indexes for table `staff_candidates`
--
ALTER TABLE `staff_candidates`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`);

--
-- Indexes for table `users`
--
ALTER TABLE `users`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `username` (`username`),
  ADD UNIQUE KEY `uq_users_email` (`email`);

--
-- Indexes for table `user_badges`
--
ALTER TABLE `user_badges`
  ADD PRIMARY KEY (`user_id`,`badge`),
  ADD KEY `badge` (`badge`);

--
-- Indexes for table `user_buffs`
--
ALTER TABLE `user_buffs`
  ADD PRIMARY KEY (`user_id`,`kind`);

--
-- Indexes for table `user_facility`
--
ALTER TABLE `user_facility`
  ADD PRIMARY KEY (`user_id`,`location`,`item_code`);

--
-- Indexes for table `user_furniture`
--
ALTER TABLE `user_furniture`
  ADD PRIMARY KEY (`id`),
  ADD KEY `user_id` (`user_id`,`location`);

--
-- Indexes for table `user_locations`
--
ALTER TABLE `user_locations`
  ADD PRIMARY KEY (`user_id`,`location`);

--
-- Indexes for table `user_seen`
--
ALTER TABLE `user_seen`
  ADD PRIMARY KEY (`user_id`,`flag`);

--
-- Indexes for table `user_wishlist`
--
ALTER TABLE `user_wishlist`
  ADD PRIMARY KEY (`user_id`,`item_code`);

--
-- Indexes for table `weekly_challenges`
--
ALTER TABLE `weekly_challenges`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `week_start` (`week_start`),
  ADD KEY `world_id` (`world_id`),
  ADD KEY `created_by` (`created_by`);

--
-- Indexes for table `worlds`
--
ALTER TABLE `worlds`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `number` (`number`);

--
-- Indexes for table `world_progress`
--
ALTER TABLE `world_progress`
  ADD PRIMARY KEY (`user_id`,`world_id`),
  ADD KEY `world_id` (`world_id`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `admin_log`
--
ALTER TABLE `admin_log`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `attacks`
--
ALTER TABLE `attacks`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `attack_scenarios`
--
ALTER TABLE `attack_scenarios`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=13;

--
-- AUTO_INCREMENT for table `attempts`
--
ALTER TABLE `attempts`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `cables`
--
ALTER TABLE `cables`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `devices`
--
ALTER TABLE `devices`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `event_log`
--
ALTER TABLE `event_log`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `game_events`
--
ALTER TABLE `game_events`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `guilds`
--
ALTER TABLE `guilds`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `guild_feed`
--
ALTER TABLE `guild_feed`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `levels`
--
ALTER TABLE `levels`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=28;

--
-- AUTO_INCREMENT for table `login_failures`
--
ALTER TABLE `login_failures`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `messages`
--
ALTER TABLE `messages`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `mock_exams`
--
ALTER TABLE `mock_exams`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `music_tracks`
--
ALTER TABLE `music_tracks`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=11;

--
-- AUTO_INCREMENT for table `objectives`
--
ALTER TABLE `objectives`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT for table `questions`
--
ALTER TABLE `questions`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=155;

--
-- AUTO_INCREMENT for table `shop_items`
--
ALTER TABLE `shop_items`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=101;

--
-- AUTO_INCREMENT for table `staff`
--
ALTER TABLE `staff`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `staff_candidates`
--
ALTER TABLE `staff_candidates`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `users`
--
ALTER TABLE `users`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `user_furniture`
--
ALTER TABLE `user_furniture`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `weekly_challenges`
--
ALTER TABLE `weekly_challenges`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `worlds`
--
ALTER TABLE `worlds`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=10;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `admin_log`
--
ALTER TABLE `admin_log`
  ADD CONSTRAINT `admin_log_ibfk_1` FOREIGN KEY (`admin_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `admin_log_ibfk_2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `attacks`
--
ALTER TABLE `attacks`
  ADD CONSTRAINT `attacks_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `attacks_ibfk_2` FOREIGN KEY (`scenario_id`) REFERENCES `attack_scenarios` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `attack_scenarios`
--
ALTER TABLE `attack_scenarios`
  ADD CONSTRAINT `attack_scenarios_ibfk_1` FOREIGN KEY (`type_code`) REFERENCES `attack_types` (`code`) ON DELETE CASCADE;

--
-- Constraints for table `attempts`
--
ALTER TABLE `attempts`
  ADD CONSTRAINT `attempts_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `attempts_ibfk_2` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `audit_queue`
--
ALTER TABLE `audit_queue`
  ADD CONSTRAINT `audit_queue_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `audit_queue_ibfk_2` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `cables`
--
ALTER TABLE `cables`
  ADD CONSTRAINT `cables_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `cables_ibfk_2` FOREIGN KEY (`a_device_id`) REFERENCES `devices` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `cables_ibfk_3` FOREIGN KEY (`b_device_id`) REFERENCES `devices` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `cables_ibfk_4` FOREIGN KEY (`cable_code`) REFERENCES `item_types` (`code`);

--
-- Constraints for table `company_history`
--
ALTER TABLE `company_history`
  ADD CONSTRAINT `company_history_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `devices`
--
ALTER TABLE `devices`
  ADD CONSTRAINT `devices_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `devices_ibfk_2` FOREIGN KEY (`item_code`) REFERENCES `item_types` (`code`);

--
-- Constraints for table `event_log`
--
ALTER TABLE `event_log`
  ADD CONSTRAINT `event_log_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `friends`
--
ALTER TABLE `friends`
  ADD CONSTRAINT `friends_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `friends_ibfk_2` FOREIGN KEY (`friend_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `game_events`
--
ALTER TABLE `game_events`
  ADD CONSTRAINT `game_events_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `gpu_purchases`
--
ALTER TABLE `gpu_purchases`
  ADD CONSTRAINT `gpu_purchases_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `guild_feed`
--
ALTER TABLE `guild_feed`
  ADD CONSTRAINT `guild_feed_ibfk_1` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `guild_feed_ibfk_2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL;

--
-- Constraints for table `guild_goals`
--
ALTER TABLE `guild_goals`
  ADD CONSTRAINT `guild_goals_ibfk_1` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `guild_members`
--
ALTER TABLE `guild_members`
  ADD CONSTRAINT `guild_members_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `guild_members_ibfk_2` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `inventory`
--
ALTER TABLE `inventory`
  ADD CONSTRAINT `inventory_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `inventory_ibfk_2` FOREIGN KEY (`item_code`) REFERENCES `item_types` (`code`);

--
-- Constraints for table `levels`
--
ALTER TABLE `levels`
  ADD CONSTRAINT `levels_ibfk_1` FOREIGN KEY (`world_id`) REFERENCES `worlds` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `level_progress`
--
ALTER TABLE `level_progress`
  ADD CONSTRAINT `level_progress_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `level_progress_ibfk_2` FOREIGN KEY (`level_id`) REFERENCES `levels` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `messages`
--
ALTER TABLE `messages`
  ADD CONSTRAINT `messages_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `mock_exams`
--
ALTER TABLE `mock_exams`
  ADD CONSTRAINT `mock_exams_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `password_resets`
--
ALTER TABLE `password_resets`
  ADD CONSTRAINT `password_resets_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `progress`
--
ALTER TABLE `progress`
  ADD CONSTRAINT `progress_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `progress_ibfk_2` FOREIGN KEY (`objective_id`) REFERENCES `objectives` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `questions`
--
ALTER TABLE `questions`
  ADD CONSTRAINT `questions_ibfk_1` FOREIGN KEY (`world_id`) REFERENCES `worlds` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `questions_ibfk_2` FOREIGN KEY (`level_id`) REFERENCES `levels` (`id`) ON DELETE SET NULL;

--
-- Constraints for table `raid_contributions`
--
ALTER TABLE `raid_contributions`
  ADD CONSTRAINT `raid_contributions_ibfk_1` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `raid_contributions_ibfk_2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `raid_rewards`
--
ALTER TABLE `raid_rewards`
  ADD CONSTRAINT `raid_rewards_ibfk_1` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `raid_rewards_ibfk_2` FOREIGN KEY (`challenge_id`) REFERENCES `weekly_challenges` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `shop_items`
--
ALTER TABLE `shop_items`
  ADD CONSTRAINT `shop_items_ibfk_1` FOREIGN KEY (`item_code`) REFERENCES `item_types` (`code`);

--
-- Constraints for table `staff`
--
ALTER TABLE `staff`
  ADD CONSTRAINT `fk_staff_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `staff_candidates`
--
ALTER TABLE `staff_candidates`
  ADD CONSTRAINT `fk_cand_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_badges`
--
ALTER TABLE `user_badges`
  ADD CONSTRAINT `user_badges_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `user_badges_ibfk_2` FOREIGN KEY (`badge`) REFERENCES `badges` (`code`) ON DELETE CASCADE;

--
-- Constraints for table `user_buffs`
--
ALTER TABLE `user_buffs`
  ADD CONSTRAINT `user_buffs_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_facility`
--
ALTER TABLE `user_facility`
  ADD CONSTRAINT `fk_facility_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_furniture`
--
ALTER TABLE `user_furniture`
  ADD CONSTRAINT `user_furniture_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_locations`
--
ALTER TABLE `user_locations`
  ADD CONSTRAINT `user_locations_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_seen`
--
ALTER TABLE `user_seen`
  ADD CONSTRAINT `user_seen_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `user_wishlist`
--
ALTER TABLE `user_wishlist`
  ADD CONSTRAINT `user_wishlist_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `weekly_challenges`
--
ALTER TABLE `weekly_challenges`
  ADD CONSTRAINT `weekly_challenges_ibfk_1` FOREIGN KEY (`world_id`) REFERENCES `worlds` (`id`) ON DELETE SET NULL,
  ADD CONSTRAINT `weekly_challenges_ibfk_2` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`) ON DELETE SET NULL;

--
-- Constraints for table `world_progress`
--
ALTER TABLE `world_progress`
  ADD CONSTRAINT `world_progress_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `world_progress_ibfk_2` FOREIGN KEY (`world_id`) REFERENCES `worlds` (`id`) ON DELETE CASCADE;
SET FOREIGN_KEY_CHECKS=1;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
