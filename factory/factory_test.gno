package factory

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

func TestLaunchToken(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice")
	bob := testutils.TestAddress("bob")

	testing.SetOriginCaller(alice)
	key := LaunchToken(cross(cur), "Mead Coin", "MEAD", 6, 1_000_000_000)
	if !strings.HasSuffix(key, ".MEAD") {
		t.Errorf("registry key %q should end .MEAD", key)
	}
	uassert.Equal(t, TokenCount(), 1)
	uassert.Equal(t, TotalSupply("MEAD"), int64(1_000_000_000))
	uassert.Equal(t, BalanceOf("MEAD", alice), int64(1_000_000_000))
	uassert.Equal(t, CreatorOf("MEAD"), alice)
	uassert.Equal(t, RegistryKey("MEAD"), key)

	// transfer + approve/transferFrom wrappers work for AMM pulls
	Transfer(cross(cur), "MEAD", bob, 5_000)
	uassert.Equal(t, BalanceOf("MEAD", bob), int64(5_000))
	Approve(cross(cur), "MEAD", bob, 7_000)
	testing.SetOriginCaller(bob)
	TransferFrom(cross(cur), "MEAD", alice, bob, 7_000)
	uassert.Equal(t, BalanceOf("MEAD", bob), int64(12_000))
	uassert.Equal(t, Allowance("MEAD", alice, bob), int64(0))

	// Render lists the token
	out := Render("")
	if !strings.Contains(out, "MEAD") || !strings.Contains(out, "Tokens launched: 1") {
		t.Errorf("Render missing token:\n%s", out)
	}
}

func TestLaunchTokenRejects(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice2")
	testing.SetOriginCaller(alice)
	LaunchToken(cross(cur), "Ale", "ALE", 6, 100)

	uassert.AbortsWithMessage(t, cur, "factory: symbol already launched in this tavern", func() {
		LaunchToken(cross(cur), "Ale Two", "ALE", 6, 100)
	})
	uassert.AbortsWithMessage(t, cur, "factory: decimals must be 0..9 (6 recommended)", func() {
		LaunchToken(cross(cur), "Stout", "STOUT", 18, 100)
	})
	uassert.AbortsWithMessage(t, cur, "factory: initialSupply must not be negative", func() {
		LaunchToken(cross(cur), "Porter", "PORT", 6, -1)
	})
}
