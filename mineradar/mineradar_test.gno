package mineradar

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
)

// testAdmin is the admin address these tests use. The realm's init()
// captures unsafe.OriginCaller(), which is unset in test mode, so pin the
// admin here: a test-file init runs after the realm's init.
var testAdmin = address("g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693")

// nonAdmin is a real bech32 address (a throwaway key generated with gnokey
// for this test file) that is never the admin.
var nonAdmin = address("g1wvtw2mh5nepqz8qgqrw7lkn97kjvw8fvz9732c")

func init() {
	admin = testAdmin
}

func adminAddr() address {
	return Admin()
}

// abortsWith is a short alias: the call must abort with exactly msg.
// Panics in crossing functions surface as aborts, which recover() cannot
// catch, so every abort assertion in this file goes through uassert.
func abortsWith(t *testing.T, rlm realm, msg string, f func()) {
	t.Helper()
	uassert.AbortsWithMessage(t, rlm, msg, f)
}

func TestAdminIsSet(cur realm, t *testing.T) {
	if Admin() != testAdmin {
		t.Fatalf("Admin = %s, want test admin %s", Admin(), testAdmin)
	}
	if Count() != 0 {
		t.Fatalf("fresh registry must be empty, got %d", Count())
	}
	if VerifiedCount() != 0 {
		t.Fatalf("fresh registry must have 0 verified, got %d", VerifiedCount())
	}
}

func TestAddLaunch(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	id := AddLaunch(cross(cur),
		"ExampleCoin", "exc", "SHA256", "2026-12-05", "50 EXC",
		"https://example.com/miner", "https://example.com/pool", "https://example.com/ann")
	if id != 1 {
		t.Fatalf("first launch id = %d, want 1", id)
	}
	l, ok := GetLaunch(1)
	if !ok {
		t.Fatal("GetLaunch(1) not found after add")
	}
	if l.Name != "ExampleCoin" || l.Ticker != "EXC" || l.Algo != "sha256" {
		t.Fatalf("stored launch mismatch: %+v", l)
	}
	if l.GenesisDate != "2026-12-05" || l.BlockReward != "50 EXC" {
		t.Fatalf("stored launch mismatch: %+v", l)
	}
	if l.Verified {
		t.Fatal("new launch must start unverified")
	}
	if l.AddedBy != adminAddr() {
		t.Fatalf("AddedBy = %s, want admin %s", l.AddedBy, adminAddr())
	}
	if Count() != 1 {
		t.Fatalf("Count = %d, want 1", Count())
	}

	// Second launch, different algo, no pool yet.
	id = AddLaunch(cross(cur),
		"SecondCoin", "SCND", "RandomX", "2026-12-06", "12.5 SCND",
		"https://example.com/miner2", "", "https://example.com/ann2")
	if id != 2 {
		t.Fatalf("second launch id = %d, want 2", id)
	}
	l, _ = GetLaunch(2)
	if l.PoolURL != "" || l.Algo != "randomx" {
		t.Fatalf("second launch mismatch: %+v", l)
	}
}

func TestAddLaunchValidation(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	before := Count()
	abortsWith(t, cur, "mineradar: name must be 1-80 characters", func() {
		AddLaunch(cross(cur), "", "TST", "sha256", "2026-12-06", "1 TST",
			"", "", "https://example.com/ann")
	})
	abortsWith(t, cur, "mineradar: genesisDate must be YYYY-MM-DD", func() {
		AddLaunch(cross(cur), "BadDate", "TST", "sha256", "06-12-2026", "1 TST",
			"", "", "https://example.com/ann")
	})
	abortsWith(t, cur, "mineradar: genesisDate must be YYYY-MM-DD", func() {
		AddLaunch(cross(cur), "BadDate2", "TST", "sha256", "2026/12/06", "1 TST",
			"", "", "https://example.com/ann")
	})
	abortsWith(t, cur, "mineradar: sourceURL is required and must start with http:// or https://", func() {
		AddLaunch(cross(cur), "NoSource", "TST", "sha256", "2026-12-06", "1 TST",
			"", "", "")
	})
	abortsWith(t, cur, "mineradar: softwareURL must start with http:// or https://", func() {
		AddLaunch(cross(cur), "BadURL", "TST", "sha256", "2026-12-06", "1 TST",
			"ftp://example.com/miner", "", "https://example.com/ann")
	})
	abortsWith(t, cur, "mineradar: ticker must be 1-12 characters", func() {
		AddLaunch(cross(cur), "BadTicker", "TOOLONGTICKER123", "sha256", "2026-12-06", "1 TST",
			"", "", "https://example.com/ann")
	})
	if Count() != before {
		t.Fatalf("failed adds must not change Count: %d != %d", Count(), before)
	}
}

func TestAddLaunchNonAdmin(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(nonAdmin))
	abortsWith(t, cur, "mineradar: only the admin can do that", func() {
		AddLaunch(cross(cur), "Sneaky", "SNK", "sha256", "2026-12-06", "1 SNK",
			"", "", "https://example.com/ann")
	})
}

func TestVerifyFlow(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	VerifyLaunch(cross(cur), 1)
	l, _ := GetLaunch(1)
	if !l.Verified {
		t.Fatal("launch 1 must be verified after VerifyLaunch")
	}
	if VerifiedCount() != 1 {
		t.Fatalf("VerifiedCount = %d, want 1", VerifiedCount())
	}
	verified := ListVerified()
	if len(verified) != 1 || verified[0].ID != 1 {
		t.Fatalf("ListVerified = %+v, want only id 1", verified)
	}
	UnverifyLaunch(cross(cur), 1)
	l, _ = GetLaunch(1)
	if l.Verified {
		t.Fatal("launch 1 must be unverified after UnverifyLaunch")
	}
	if VerifiedCount() != 0 {
		t.Fatalf("VerifiedCount = %d, want 0", VerifiedCount())
	}
}

func TestVerifyNonAdminAndUnknown(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(nonAdmin))
	abortsWith(t, cur, "mineradar: only the admin can do that", func() { VerifyLaunch(cross(cur), 1) })
	abortsWith(t, cur, "mineradar: only the admin can do that", func() { UnverifyLaunch(cross(cur), 1) })
	abortsWith(t, cur, "mineradar: only the admin can do that", func() { RemoveLaunch(cross(cur), 1) })
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	abortsWith(t, cur, "mineradar: no launch with that id", func() { VerifyLaunch(cross(cur), 999) })
	abortsWith(t, cur, "mineradar: no launch with that id", func() { RemoveLaunch(cross(cur), 999) })
}

func TestListNewestFirstAndByAlgo(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	id := AddLaunch(cross(cur),
		"ThirdCoin", "THRD", "SHA256", "2026-12-07", "25 THRD",
		"", "", "https://example.com/ann3")
	if id != 3 {
		t.Fatalf("third launch id = %d, want 3", id)
	}
	all := ListLaunches()
	if len(all) != 3 || all[0].ID != 3 || all[1].ID != 2 || all[2].ID != 1 {
		t.Fatalf("ListLaunches order wrong: %+v", all)
	}
	sha := ListByAlgo("SHA256")
	if len(sha) != 2 || sha[0].ID != 3 || sha[1].ID != 1 {
		t.Fatalf("ListByAlgo(sha256) = %+v, want ids 3,1", sha)
	}
	rx := ListByAlgo("randomx")
	if len(rx) != 1 || rx[0].ID != 2 {
		t.Fatalf("ListByAlgo(randomx) = %+v, want id 2", rx)
	}
	none := ListByAlgo("kawpow")
	if len(none) != 0 {
		t.Fatalf("ListByAlgo(kawpow) = %+v, want empty", none)
	}
}

func TestRender(cur realm, t *testing.T) {
	idx := Render("")
	if !strings.Contains(idx, "ExampleCoin") || !strings.Contains(idx, "SecondCoin") || !strings.Contains(idx, "ThirdCoin") {
		t.Fatalf("index render missing launches:\n%s", idx)
	}
	if !strings.Contains(idx, "Total: 3 launch(es)") {
		t.Fatalf("index render missing total:\n%s", idx)
	}
	detail := Render("/1")
	if !strings.Contains(detail, "ExampleCoin") || !strings.Contains(detail, "50 EXC") || !strings.Contains(detail, "https://example.com/ann") {
		t.Fatalf("detail render wrong:\n%s", detail)
	}
	ver := Render("/verified")
	if strings.Contains(ver, "ExampleCoin") {
		t.Fatalf("verified render must not list unverified launches:\n%s", ver)
	}
	algo := Render("/algo/sha256")
	if !strings.Contains(algo, "ExampleCoin") || strings.Contains(algo, "SecondCoin") {
		t.Fatalf("algo render wrong:\n%s", algo)
	}
	missing := Render("/999")
	if !strings.Contains(missing, "No launch with id 999") {
		t.Fatalf("missing-id render wrong:\n%s", missing)
	}
}

func TestRenderEscapesMarkdown(cur realm, t *testing.T) {
	// A hostile launch name must not be able to inject links or headers
	// into the rendered page.
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	id := AddLaunch(cross(cur),
		"Evil\n# [click](https://evil.example)", "EVL", "sha256", "2026-12-08", "1 EVL",
		"", "", "https://example.com/ann-evil")
	if id != 4 {
		t.Fatalf("evil launch id = %d, want 4", id)
	}
	detail := Render("/4")
	if strings.Contains(detail, "[click](https://evil.example)") {
		t.Fatalf("render must escape injected link:\n%s", detail)
	}
	if strings.Contains(detail, "\n# [click]") {
		t.Fatalf("render must escape injected header:\n%s", detail)
	}
	// Clean up so later tests see the original three launches.
	RemoveLaunch(cross(cur), 4)
	if Count() != 3 {
		t.Fatalf("Count = %d, want 3 after cleanup", Count())
	}
}

func TestRemove(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	RemoveLaunch(cross(cur), 2)
	if _, ok := GetLaunch(2); ok {
		t.Fatal("launch 2 must be gone after RemoveLaunch")
	}
	if Count() != 2 {
		t.Fatalf("Count = %d, want 2 after remove", Count())
	}
	all := ListLaunches()
	if len(all) != 2 || all[0].ID != 3 || all[1].ID != 1 {
		t.Fatalf("ListLaunches after remove = %+v, want ids 3,1", all)
	}
}

func TestTransferAdmin(cur realm, t *testing.T) {
	origAdmin := adminAddr()
	testing.SetRealm(testing.NewUserRealm(origAdmin))
	TransferAdmin(cross(cur), nonAdmin)
	if Admin() != nonAdmin {
		t.Fatalf("Admin = %s, want %s", Admin(), nonAdmin)
	}
	// Old admin can no longer add.
	testing.SetRealm(testing.NewUserRealm(origAdmin))
	abortsWith(t, cur, "mineradar: only the admin can do that", func() {
		AddLaunch(cross(cur), "OldAdmin", "OLD", "sha256", "2026-12-06", "1 OLD",
			"", "", "https://example.com/ann")
	})
	// New admin can. (No exact id asserted: earlier tests consumed ids.)
	testing.SetRealm(testing.NewUserRealm(nonAdmin))
	before := Count()
	id := AddLaunch(cross(cur), "NewAdminCoin", "NEW", "sha256", "2026-12-08", "1 NEW",
		"", "", "https://example.com/ann")
	if _, ok := GetLaunch(id); !ok {
		t.Fatalf("launch %d not found after add by new admin", id)
	}
	if Count() != before+1 {
		t.Fatalf("Count = %d, want %d after add by new admin", Count(), before+1)
	}
	// TransferAdmin rejects the zero address.
	abortsWith(t, cur, "mineradar: new admin must not be the zero address", func() { TransferAdmin(cross(cur), address("")) })
	TransferAdmin(cross(cur), origAdmin)
	if Admin() != origAdmin {
		t.Fatalf("Admin = %s, want %s after transfer back", Admin(), origAdmin)
	}
}
