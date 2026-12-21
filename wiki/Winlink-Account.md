# Winlink account

Settings → **Winlink account**. The password is stored in the macOS keychain,
never in a file.

## I have an account
Enter callsign, locator and password. Maclink checks them with Winlink
(internet needed). Without internet you can save the password unchecked.
If a standalone Pat is configured on the Mac, its details can be loaded.

## New account
Choose **Create a new account**, enter a password (6–12 characters) and a
recovery e-mail outside Winlink, accept the Winlink terms. The account is
created through Pat's Winlink API client.

## Changing the password
Neither Pat nor Maclink can change the account password itself.
1. Change it at **winlink.org** (log in → *My Account*) or in Winlink Express.
2. In Maclink choose **Change password…** and enter the new one; Maclink
   checks and saves it. A new password may take a few minutes to start working.

The **recovery e-mail** can be read and changed in the same section.

## Winlink API key

Needed only for requesting the gateway list over the air (see
[RMS stations](RMS-Stations)). Keys are issued to *programs* by the Winlink
Development Team (not to users). Official release builds carry a built-in key,
so the field can stay empty; fill it in only to use your own key. A build made
without the key needs you to enter one here. See
[Building → Winlink program key](Building#winlink-program-key).
