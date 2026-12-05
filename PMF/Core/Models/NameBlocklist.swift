//
//  NameBlocklist.swift
//  PMF
//
//  ─────────────────────────────────────────────────────────────────────────────────────────
//  CONTENT WARNING AND DISCLAIMER
//
//  This file contains offensive language: swear words, slurs, other rude words and words
//  for violent actions, in English and French. They are here on purpose and only so the app
//  can refuse them in usernames and display names (NameFilter). Nothing in this file is shown to anyone, and the
//  words must not be used anywhere else in the app.
//
//  The list is not complete and never will be: new slang, other languages and creative
//  spellings get through. It is a first line of defence, not moderation. Reporting and the
//  admin review (planned before the app is published) handle what it misses, and the app
//  check can be skipped by anyone calling the API directly (a backend check is planned
//  after the demo).
//
//  How the list works:
//  - Each word appears once, lowercase and without accents. NameFilter handles upper case,
//    accents (é, ç, œ…), numbers and symbols used as letters (0→o, 1→i or l, 3→e, 4→a, 5→s,
//    @→a, $→s…), separators (_ . spaces) and repeated letters (fuuuck).
//  - `anywhere`: long, unambiguous words, refused wherever they appear in a name.
//  - `wholeWord`: short or ambiguous words that are also parts of ordinary words ("class",
//    "contact", "technique", "culture"), refused only when they are the whole name or a whole
//    part of it between separators or digits.
//  - `allowed`: ordinary words that contain an `anywhere` word ("Scunthorpe"); they are
//    removed from a name before it is checked.
//  - To add a word: pick the tier by asking whether it appears inside common English or French
//    words or names, add it once, run NameFilterTests (its innocent-name list must still pass)
//    and have the change reviewed by the team.
//  ─────────────────────────────────────────────────────────────────────────────────────────

import Foundation

nonisolated enum NameBlocklist {
    /// Refused anywhere in a name.
    static let anywhere: [String] = [
        // English: swear words and insults
        "fuck", "shit", "cunt", "bitch", "bastard", "asshole", "arsehole", "asswipe", "butthole",
        "dumbass", "jackass", "dickhead", "cocksucker", "goddamn", "bollocks", "wanker", "twat",
        "whore", "slut", "skank", "scumbag",
        // English: sexual terms
        "dildo", "blowjob", "handjob", "rimjob", "jizz", "titties", "vagina", "clitoris",
        "orgasm", "porn", "deepthroat", "bukkake", "creampie", "gangbang", "nutsack",
        "ballsack", "scrotum", "pedophile", "paedophile",
        // English: slurs
        "faggot", "nigger", "nigga", "shemale", "tranny", "wetback", "raghead", "towelhead",
        "beaner", "redskin", "chingchong", "golliwog", "jigaboo", "porchmonkey", "junglebunny",
        "polack", "mongoloid", "retard",
        // Hate and extremist terms
        "hitler", "swastika", "siegheil", "whitepower",
        // Violent actions
        "murder", "strangle", "stabbing", "behead", "decapitate", "slaughter", "massacre",
        "lynching", "torture", "molest", "suicide", "genocide", "terrorist", "killyourself",
        // French: swear words and insults
        "putain", "salope", "connard", "connasse", "encule", "merde", "batard", "salaud",
        "branleur", "trouduc", "couilles", "poufiasse", "pouffiasse", "grognasse", "petasse",
        // French: slurs
        "tafiole", "gouine", "negre", "bougnoule", "youpin", "chinetoque", "bamboula",
        "niakoue", "trisomique",
        // French: violent actions
        "meurtre", "etrangler", "egorger", "poignarder", "decapiter", "violer", "assassiner",
        // Québec swear words
        "tabarnak", "tabarnac", "calisse", "marde", "crosseur",
    ]

    /// Refused when they are the whole name or a whole part of it.
    static let wholeWord: [String] = [
        // English: swear words and insults
        "ass", "arse", "piss", "crap", "damn", "prick", "bugger", "wank", "douche", "moron",
        "fck", "fuk", "fuq", "stfu", "wtf", "gtfo", "kys", "cuck",
        // English: sexual terms
        "dick", "cock", "cum", "spunk", "tits", "boob", "boobs", "anal", "anus", "penis", "clit",
        "boner", "sex", "horny", "milf", "orgy", "rape", "rapist", "pedo", "hoe", "thot",
        // English: slurs
        "fag", "dyke", "homo", "lesbo", "spaz", "cripple", "spic", "kike", "chink", "gook", "paki",
        "jap", "coon", "dago", "wop", "sambo", "hymie", "squaw",
        // Hate and extremist terms
        "nazi", "nazis", "heil", "kkk", "1488",
        // Violent actions ("rape" and "rapist" are under sexual terms)
        "kill", "killer", "kills", "stab", "shoot", "shooter", "bomb", "bomber", "assault",
        // French: swear words and insults
        "con", "conne", "cul", "pute", "putes", "nique", "ntm", "fdp", "abruti", "debile",
        "cretin", "garce", "foutre", "ordure", "bite", "chatte", "zizi", "couille",
        // French: slurs
        "pd", "pede", "tapette", "fif", "triso", "mongol", "bicot",
        // French: violent actions
        "tuer", "tueur", "tuez", "viol", "violeur",
        // Québec swear words (also ordinary words when written alone)
        "tabernacle", "calice", "crisse", "criss", "ostie", "osti", "hostie", "esti", "ciboire",
        "sacrament", "sacrement", "viarge", "plotte",
    ]

    /// Ordinary words that contain an `anywhere` word. Removed from a name before checking.
    static let allowed: [String] = [
        "scunthorpe", "shiitake", "shitake", "matsushita", "retardant", "salopette",
    ]
}
