local _, HP = ...
-- English text is the key. Locales\<locale>.lua fills HP.Strings for its client.
function HP.L(key)
    local strings = HP.Strings
    return strings and strings[key] or key
end
