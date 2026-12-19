import Toybox.Lang;

// Colours shared by every face. Layout code never hard-codes a colour;
// it picks from here (or from the user's accent choice).
module Palette {
    const TEXT = 0xF5F6F7;        // primary text
    const MUTED = 0x9AA3AC;       // secondary labels (AM/PM, low/high): dimmer than values, still readable
    const SUBTLE = 0xA0A8B0;      // neutral icons (bell, footprints, ...)
    const TRACK = 0x22272D;       // empty part of arcs and bars
    const BAR = 0xB4BAC0;         // light gray bar fill
    const CORAL = 0xE35B3B;       // heart, low battery
    const AMBER = 0xE5A93C;       // caution, stress, intensity
    const YELLOW = 0xF2C94C;      // weather, flame core
    const ORANGE = 0xF08A3C;      // calories
    const BLUE = 0x4DA3FF;        // Bluetooth, Body Battery
    const VIOLET = 0xA98BF0;      // UV
    const GREEN = 0x5BD16A;       // training status, a full gauge

    // Memory-in-pixel screens only have 64 colours; these read better there
    const MIP_TRACK = 0x555555;
    const MIP_MUTED = 0xAAAAAA;

    // Always-on (AMOLED low power): dim, to stay well under the lit-pixel limit
    const AOD_HOURS = 0x8A8D91;
    const AOD_DATE = 0x4A5058;

    // Accent choices, in the order of the AccentColor setting
    // Sage, Glacier, Ember, Lime, Coral, Gold, Violet, White
    const ACCENTS = [0x8FB5A3, 0x7FB8E0, 0xF08A3C, 0xB5E061, 0xE35B3B, 0xF2C94C, 0xA98BF0, 0xF5F6F7];
    const ACCENTS_DIM = [0x4D665B, 0x3E5A70, 0x7A4520, 0x5A7030, 0x702D1D, 0x796426, 0x544578, 0x7A7B7C];
}
