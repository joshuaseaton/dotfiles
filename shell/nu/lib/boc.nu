# Utilities related to the Bank of Canada

use std/log

const URL = "https://www.bankofcanada.ca/valet/observations/FXUSDCAD/json"

# Returns the USD/CAD exchange rate for a given date (in YYYY-MM-DD format). If
# no date is provided, the most recent exchange rate is returned.
@example "Get the most recent rate" "boc usd-cad"
@example "Get the rate on a given date" "boc usd-cad 2024-01-02" --result "1.3316"
export def usd-cad [date?: string] {
    let url = $URL + (if $date == null {
        "?recent=1"
    } else {
        $"?start_date=($date)&end_date=($date)"
    })
    let rate = http get $url | get observations.FXUSDCAD.v.0?
    if $rate == null {
        if $date == null {
            log error "No recent USD/CAD exchange rate found"
        } else {
            log error $"No USD/CAD exchange rate found for date: ($date)"
        }
        return null
    }
    $rate
}
