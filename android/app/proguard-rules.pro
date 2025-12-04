## ProGuard / R8 rules for Nubliink
# This file was added to suppress R8 missing-class warnings generated during
# release build. If you get runtime ClassNotFound errors, you must instead
# include the missing dependency or add more specific -keep rules.

# Suppress warnings for optional Stripe push provisioning classes referenced
# by the React Native Stripe plugin. These classes may be absent depending
# on the stripe-android version used; -dontwarn prevents R8 from failing the
# build due to missing optional classes.
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivity$g
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivityStarter$Args
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivityStarter$Error
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivityStarter
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningEphemeralKeyProvider

# You can add further -keep/-dontwarn rules here if R8 suggests them in
# build/app/outputs/mapping/release/missing_rules.txt
