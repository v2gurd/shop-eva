Tabriz Shose — customer authentication update

Files:
- index.html: complete storefront with the existing design and mobile layout preserved; customer authentication now uses username/password and security-question recovery (no SMS/OTP).
- verify.html: redirects any old SMS verification URL back to index.html.

Upload both files to the root of the shop-eva GitHub Pages repository, replacing the existing index.html and verify.html.

The frontend calls the already-deployed Supabase Edge Function:
https://psvesfkxtmlnjyhphsfs.supabase.co/functions/v1/customer-username-auth

Registration password policy: at least 12 characters with lowercase, uppercase, number, and symbol.
Username policy: 3–24 lowercase English letters, digits, or underscore.
Security answers are submitted to the server for salted hashing and verification; no SMS OTP is used.

Important: this package does not contain any Supabase service-role key. The public publishable key is used only for the browser request to the Edge Function.
