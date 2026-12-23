extends Node
## Messages between the game logic and the interface.
@warning_ignore_start("unused_signal")

## Lines for the dialog box: [{ who, text }]; replace drops what is queued.
signal said(lines: Array, replace: bool)
## Large centred message; kind "", "good", "bad", "wasted" or "busted".
signal banner(title: String, sub: String, kind: String)
## An achievement (Feats.LIST) was unlocked.
signal achieved(id: String)
## A small note (kept short; most play without it).
signal note(text: String)
## A sound at a place in the map frame, near enough to hear.
signal heard(name: String, x: float, y: float, h: float)
signal district(name: String, parents: String)

func say(who: String, text: String, replace := false) -> void: said.emit([{ "who": who, "text": text }], replace)
