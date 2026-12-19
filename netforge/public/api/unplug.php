<?php
declare(strict_types=1);
require __DIR__ . '/../../src/bootstrap.php';

use NetForge\Api;
use NetForge\GameError;
use NetForge\GameState;
use NetForge\Rules;

// POST {cable: id} -> pulls a cable out; it goes back to the inventory.
// POST {device: id} -> pulls every cable out of that device.
$uid = Api::begin('POST');
Api::run(function () use ($uid): void {
    $in = Api::body();
    $id = $in['cable'] ?? null;
    $device = $in['device'] ?? null;
    if (!is_int($id) && !is_int($device)) {
        throw new GameError('Pick a cable to unplug.');
    }
    \NetForge\Progress\Income::accrue($uid); // settle income at the old rate before the network changes
    if (is_int($device)) {
        Rules::unplugAll($uid, $device);
    } else {
        Rules::unplug($uid, $id);
    }
    Api::ok(['state' => GameState::load($uid)]);
});
