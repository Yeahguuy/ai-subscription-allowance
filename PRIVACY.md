# Privacy

AI Subscription Allowance is designed to work locally.

## Information it reads

The Chrome extension reads only the visible usage information needed for the
dashboard from the signed-in provider usage pages listed in
`extension/providers.json`:

- Remaining or used percentage
- Reset text
- Timestamp
- Page-reading error, if one occurs
- Whether a known "you have reached your limit" notice is present on the page

That last item exists because free plans usually publish no percentage. It is a
check for specific phrases in the page text, listed openly as `limitBanner` in
`providers.json`. It records only that a limit notice was found. It does not
read, count, or store conversations, prompts, or replies.

The extension also keeps a short rolling series of past percentages, on your own
machine, purely to work out whether you are on pace to run out before your
allowance resets. It is at most 24 numbers per provider and nothing else.

## Information it does not collect

It does not request, read, or store:

- API keys
- Passwords
- Authentication cookies
- Conversation content
- Prompt text
- Payment-card information
- General browsing history

## Where data goes

Readings are stored in Chrome extension local storage and sent to the Windows
companion at `http://127.0.0.1:4011`. That loopback address refers to the same
computer. The Windows companion stores its latest reading under the current
user's local application-data folder.

The project contains no analytics, advertising, telemetry, or external data
collection service.

The providers themselves receive ordinary page requests when their usage pages
are opened or refreshed. Their own privacy policies apply to those requests.
