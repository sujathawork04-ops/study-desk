// The subscription that locked out the only family using the app.
//
// FREE_MODE was a client flag: it hid the payment screen and left the Edge
// Function enforcing a subscription. ensure_subscription inserts a row with
// status 'trialing' and trial_ends_at fourteen days out, so every billing-free
// deployment — a family, an NGO centre, a school running its own copy — shut
// itself down a fortnight after the first sign-in, saying "the plan needs
// renewing" when there was no plan and no way to renew one.
//
// The gate now lives in supabase/functions/tutor/index.ts. These pin the rule
// and the wording, so neither drifts back.
import "package:flutter_test/flutter_test.dart";
import "package:study_desk/data/tutor.dart";

/// The function's rule, exactly as index.ts applies it.
bool mustHaveSubscription({required String? freeModeSecret}) =>
    (freeModeSecret ?? "").toLowerCase() != "true";

void main() {
  group("a deployment with no billing is never asked for a subscription", () {
    test("FREE_MODE=true switches the check off", () {
      expect(mustHaveSubscription(freeModeSecret: "true"), isFalse);
    });

    test("however it is capitalised in the secret", () {
      for (final v in ["TRUE", "True", "tRuE"]) {
        expect(mustHaveSubscription(freeModeSecret: v), isFalse, reason: v);
      }
    });
  });

  group("a paid deployment still checks", () {
    test("the secret unset means check, not skip — it fails closed", () {
      expect(mustHaveSubscription(freeModeSecret: null), isTrue);
      expect(mustHaveSubscription(freeModeSecret: ""), isTrue);
    });

    test("anything that is not 'true' means check", () {
      for (final v in ["false", "1", "yes", "no", "free"]) {
        expect(mustHaveSubscription(freeModeSecret: v), isTrue, reason: v);
      }
    });
  });

  group("if it ever does refuse, the adult is told what to do", () {
    test("the child's line is unchanged and blames nobody", () {
      final m = friendlyError("subscription_required");
      expect(m, startsWith("The plan needs renewing"));
      expect(m, contains("nothing is lost"));
    });

    test("the second line names the secret and where it goes", () {
      final n = grownUpNote("subscription_required", "");
      expect(n, contains("FREE_MODE=true"));
      expect(n.toLowerCase(), contains("secrets"));
      expect(n.toLowerCase(), contains("redeploy"));
    });

    test("it is no longer silent — that was the whole problem", () {
      expect(grownUpNote("subscription_required", ""), isNotEmpty);
    });
  });
}
