# Originally cribbed from https://github.com/nushell/nu_scripts/blob/main/sourced/cool-oneliners/dict.nu

# Looks up the provided word or phrase in the dictionary.
@example "Look up a phrase" "dict ice cream"
@example "Get the phonetic spellings of a word" "dict --phonetics tomato"
export def main [
    ...words: string,  # The word or phrase to look up
    --phonetics,  # If passed the phonetics will be returned instead of the definitions
] {
    let url = 'https://api.dictionaryapi.dev/api/v2/entries/en/' + ($words | str join " " | url encode)
    let result = http get --full --allow-errors $url
    match $result.status {
        200 => {}
        404 => { error make --unspanned $"Unknown entry: \"($words | str join ' ')\"" }
        null => { error make --unspanned $"Request failed: ($result.error)" }
        $code => { error make --unspanned $"HTTP error: ($code)" }
    }
    let body = $result.body
    if $phonetics {
        return ($body | get --optional phonetics.0.text | compact)
    }
    $body
    | get meanings
    | flatten
    | select partOfSpeech definitions
    | flatten
    | flatten
    | reject synonyms antonyms
    | default null example
    | rename "part of speech"
}
