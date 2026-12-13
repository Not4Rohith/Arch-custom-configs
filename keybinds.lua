-- =============================================================================
-- Rohith custom keybinds
-- =============================================================================

hl.bind(
    "CTRL + ALT + 4",
    hl.dsp.exec_cmd('sh -c "~/.local/bin/auto-wifi.sh"'),
    { description = "Auto WiFi" }
)

hl.bind(
    "CTRL + ALT + V",
    hl.dsp.exec_cmd("~/scripts/toggle_speech_script1.sh"),
    { description = "Voice typing" }
)

hl.bind(
    "CTRL + ALT + P",
    hl.dsp.exec_cmd("/home/rohith/scripts/connect-phone.sh"),
    { description = "Connect phone" }
)

hl.bind(
    "SUPER + ALT + V",
    hl.dsp.exec_cmd("/home/rohith/scripts/voice_toggle.sh"),
    { description = "Voice to clipboard" }
)

hl.bind(
    "CTRL + ALT + SHIFT + P",
    hl.dsp.exec_cmd("~/scripts/mouse_on_phone.sh"),
    { description = "Mouse on phone" }
)

hl.bind(
    "SUPER + SHIFT + Period",
    hl.dsp.exec_cmd([[bash -c 'pkill plasma-emojier || plasma-emojier']]),
    { description = "Emoji picker" }
)

hl.bind("ALT + TAB", function()
    hl.dispatch(hl.dsp.window.cycle_next())   -- Change focus to another window
    hl.dispatch(hl.dsp.window.bring_to_top()) -- Bring it to the top
end)


hl.bind(
    "ALT + S",
    hl.dsp.focus({ workspace = "e+1" })
)

hl.bind(
    "ALT + A",
    hl.dsp.focus({ workspace = "e-1" })
)
