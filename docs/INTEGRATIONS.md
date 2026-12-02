# ROVIX provider integration checklist

## Current implementation boundary
The mobile app currently creates a `pending` order in Supabase. That is an order record, not a payment. Never mark it paid from a mobile redirect or client-side response.

## QiCard
- API documentation: https://developers-gate.qi.iq/docs/getting-started/payment-gateway-intro
- Sandbox API base: `https://uat-sandbox-3ds-api.qi.iq/api/v1`
- Create-payment endpoint: `POST /payment`
- Required terminal header: `X-Terminal-Id`; credentials are supplied by the acquirer.
- The backend creates the payment using the amount read from the order row, stores the provider payment ID and hosted `formUrl`, and returns only that URL to the app.
- A verified QiCard webhook plus a server-side Get Payment Status check must be the only path that changes a transaction to succeeded. The customer redirect is not proof of payment.
- Keep terminal ID, username/password or signing keys in Supabase Edge Function secrets, never in Flutter or Git.

## Asiacell OTP
- Portal: https://developer.ooredoo.com/iraq-developer-portal
- Register, wait for approval, create an app and request the CAMARA OTP API. The portal currently lists OTP as live in Iraq.
- After credentials and the approved API contract are supplied, implement send/verify server functions and then change Supabase Auth flow. Do not store OTPs in a client table or log them.

## Prime Express delivery
- Merchant/API information: https://prime.iq/en/faq/
- Prime confirms that online stores can connect using APIs, but access details are provided by its team.
- Register ROVIX as a merchant and request API documentation, credentials, webhook/event specification, test environment, COD settlement rules and rate card.
- Create shipment only after the merchant confirms fulfilment. Persist tracking number and provider status in `order_shipments`.

## Database foundation
Run `supabase/rovix_integrations_schema.sql` in the ROVIX Supabase SQL Editor. It creates private payment and shipment records with customer/seller read-only RLS. Trusted server functions must write these tables using service-role credentials held only as server secrets.

## Still required before live activation
1. QiCard merchant terminal and sandbox credentials.
2. A deployed, authenticated Supabase Edge Function for payment creation and a verified webhook/status reconciliation function.
3. Asiacell developer approval and CAMARA OTP app credentials.
4. Prime merchant approval and API credentials/specification.
5. End-to-end sandbox tests, including failed payment, duplicate webhook, refund, failed delivery and COD settlement.
