# Privacy

AI Subscription Allowance is designed to work locally.

## Information it reads

The Chrome extension reads only the visible usage information needed for the
dashboard from the signed-in ChatGPT, Claude, and Gemini usage pages:

- Remaining or used percentage
- Reset text
- Timestamp
- Page-reading error, if one occurs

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
