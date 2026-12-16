local _, P = ...

-- Keys are the English UI strings, never translated item names or saved IDs.
P.translations = {}
P.languages = {
    {"enUS", "English"}, {"deDE", "Deutsch"}, {"esES", "Español"},
    {"frFR", "Français"}, {"plPL", "Polski"}, {"ptBR", "Português (BR)"},
    {"ruRU", "Русский"},
}

local current = {}
local aliases = {enGB="enUS", esMX="esES", ptPT="ptBR"}
function P.setLanguage(code)
    local locale = code or GetLocale()
    locale = aliases[locale] or locale
    current = P.translations[locale] or {}
    P.locale = P.translations[locale] and locale or "enUS"
end

function P.L(key, ...)
    local text = current[key] or key
    if select("#", ...) > 0 then return string.format(text, ...) end
    return text
end
