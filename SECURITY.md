# Security

## Supported distribution

Download releases only from:

`https://github.com/Yeahguuy/ai-subscription-allowance`

Review the source before running it if you have any concerns. The Windows
scripts are plain text and the Chrome extension is unpacked source code.

## Local listener

The Windows companion listens only on `127.0.0.1:4011`. It accepts the small
JSON usage summary from the Chrome extension. The endpoint has no authentication
because it is local-only and the accepted information is non-secret display
data. Other software running under the same computer account could submit false
display values to this endpoint, so the widget should not be used as a security
or billing control.

## Reporting a vulnerability

Do not post secrets or exploit details in a public issue. Open a GitHub issue
with a brief, non-sensitive description and ask for a private reporting channel.
