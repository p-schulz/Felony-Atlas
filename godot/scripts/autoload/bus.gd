extends Node
## Messages between the game logic and the interface.
@warning_ignore_start("unused_signal")

## Lines for the dialog box: [{ who, text }]; replace drops what is queued.
signal said(lines: Array, replace: bool)
## Large centred message; kind "", "good" or "bad".
signal banner(title: String, sub: String, kind: String)
## A small note (kept short; most play without it).
signal note(text: String)
signal district(name: String, parents: String)

func say(who: String, text: String, replace := false) -> void: said.emit([{ "who": who, "text": text }], replace)
