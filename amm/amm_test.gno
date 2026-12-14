package amm

import (
	"strings"
	"testing"

	"gno.land/p/nt/grc20/v0"
	"gno.land/p/nt/seqid/v0"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nt/grc20reg/v0"
)

var testSeq seqid.ID

// launch mints a test token to `to`, registers it, and approves the
// AMM realm to pull from `to`. Returns the registry key.
func launch(cur realm, symbol string, to address, supply int64) string {
	token, ledger := grc20.NewToken(symbol+" Coin", symbol, 6, testSeq.Next(), cur)
	if err := ledger.Mint(to, supply); err != nil {
		panic(err.Error())
	}
	key := grc20reg.Register(cross(cur), token, symbol)
	ledgers[key] = ledger
	approve(cur, ledger, to, supply)
	return key
}

func approve(cur realm, ledger *grc20.PrivateLedger, owner address, amount int64) {
	if err := ledger.ImpersonateTeller(owner).Approve(0, cur, RealmAddress(), amount); err != nil {
		panic(err.Error())
	}
}

func balance(key string, owner address) int64 {
	return grc20reg.MustGet(key).BalanceOf(owner)
}

func TestPoolSwapAndRemove(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice-amm")
	bob := testutils.TestAddress("bob-amm")

	testing.SetOriginCaller(alice)
	mead := launch(cross(cur), "MEAD", alice, 10_000_000)
	ale := launch(cross(cur), "ALE", alice, 10_000_000)

	// Seed pool 1,000,000 / 2,000,000 -> price 2 ALE per MEAD.
	CreatePool(cross(cur), mead, ale, 1_000_000, 2_000_000)
	uassert.Equal(t, PoolCount(), 1)
	rA, rB := Reserves(mead, ale)
	uassert.Equal(t, rA, int64(1_000_000))
	uassert.Equal(t, rB, int64(2_000_000))
	uassert.Equal(t, SharesOf(mead, ale, alice), int64(2_000_000)) // shares = sorted-first amount (ALE)
	uassert.Equal(t, balance(mead, RealmAddress()), int64(1_000_000))

	// Bob swaps 10,000 MEAD -> ALE. Expected out (30bps fee):
	// fee=30, inAfterFee=9970, out=9970*2e6/(1e6+9970)=19743 (floor).
	// Give bob MEAD from alice (drawn on alice's AMM allowance).
	testing.SetOriginCaller(alice)
	transfer(cross(cur), mead, bob, 100_000)
	testing.SetOriginCaller(bob)
	approveKey(cross(cur), mead, bob, 100_000)

	quote := QuoteOut(mead, ale, 10_000)
	uassert.Equal(t, quote, int64(19_743))
	out := Swap(cross(cur), mead, ale, 10_000, 19_000)
	uassert.Equal(t, out, int64(19_743))
	uassert.Equal(t, balance(ale, bob), int64(19_743))
	rA, rB = Reserves(mead, ale)
	uassert.Equal(t, rA, int64(1_010_000)) // full amountIn incl. fee
	uassert.Equal(t, rB, int64(2_000_000-19_743))

	// Alice removes all liquidity: she gets reserves back, fee gain
	// included (MEAD side grew by bob's 10,000).
	testing.SetOriginCaller(alice)
	beforeMead := balance(mead, alice)
	outA, outB := RemoveLiquidity(cross(cur), mead, ale, 2_000_000, 0, 0)
	uassert.Equal(t, outA, int64(1_010_000))
	uassert.Equal(t, outB, int64(1_980_257))
	uassert.Equal(t, balance(mead, alice), beforeMead+1_010_000)
	uassert.Equal(t, SharesOf(mead, ale, alice), int64(0))
	uassert.Equal(t, TotalShares(mead, ale), int64(0))
}

func TestAddLiquidityProportional(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice-amm2")
	bob := testutils.TestAddress("bob-amm2")

	testing.SetOriginCaller(alice)
	stout := launch(cross(cur), "STOUT", alice, 10_000_000)
	cider := launch(cross(cur), "CIDER", alice, 10_000_000)
	CreatePool(cross(cur), stout, cider, 1_000_000, 1_000_000)

	// Bob offers 100k STOUT but only 10k CIDER: only the
	// proportional 10k/10k is pulled, 90k STOUT stays with bob.
	transfer(cross(cur), stout, bob, 200_000)
	transfer(cross(cur), cider, bob, 200_000)
	testing.SetOriginCaller(bob)
	approveKey(cross(cur), stout, bob, 200_000)
	approveKey(cross(cur), cider, bob, 200_000)
	shares := AddLiquidity(cross(cur), stout, cider, 100_000, 10_000, 9_000)
	uassert.Equal(t, shares, int64(10_000))
	uassert.Equal(t, balance(stout, bob), int64(190_000))
	uassert.Equal(t, balance(cider, bob), int64(190_000))
	uassert.Equal(t, SharesOf(stout, cider, bob), int64(10_000))
	rA, rB := Reserves(stout, cider)
	uassert.Equal(t, rA, int64(1_010_000))
	uassert.Equal(t, rB, int64(1_010_000))
}

func TestRejects(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice-amm3")
	testing.SetOriginCaller(alice)
	pale := launch(cross(cur), "PALE", alice, 1_000_000)
	dark := launch(cross(cur), "DARK", alice, 1_000_000)
	CreatePool(cross(cur), pale, dark, 100_000, 100_000)

	uassert.AbortsWithMessage(t, cur, "amm: pool already exists for this pair", func() {
		CreatePool(cross(cur), dark, pale, 1, 1)
	})
	uassert.AbortsWithMessage(t, cur, "amm: pool needs two different tokens", func() {
		CreatePool(cross(cur), pale, pale, 1, 1)
	})
	uassert.AbortsWithMessage(t, cur, "amm: output below minOut", func() {
		Swap(cross(cur), pale, dark, 1_000, 999_999)
	})
	uassert.AbortsWithMessage(t, cur, "amm: invalid shares to remove", func() {
		RemoveLiquidity(cross(cur), pale, dark, 999_999, 0, 0)
	})
	uassert.AbortsWithMessage(t, cur, "amm: pool does not exist for this pair", func() {
		Swap(cross(cur), pale, "gno.land/r/nowhere/NOPE", 1_000, 0)
	})

	out := Render("")
	if !strings.Contains(out, "Tavern AMM") || !strings.Contains(out, "Pool #") {
		t.Errorf("Render missing pool info:\n%s", out)
	}
}

// --- helpers bridging to token ledgers by registry key ---

var ledgers = map[string]*grc20.PrivateLedger{}

func transfer(cur realm, key string, to address, amount int64) {
	// Move caller's own tokens via the registry wrapper shape:
	// impersonate through the token's teller is not reachable from a
	// key, so tests route through grc20reg.TransferFrom after a
	// self-approve done in approveKey. Here the caller is the owner
	// and has approved the AMM realm in launch(), so pull+pay works.
	from := cur.Previous().Address()
	grc20reg.TransferFrom(0, cur, key, from, to, amount)
}

func approveKey(cur realm, key string, owner address, amount int64) {
	ledger := ledgers[key]
	if ledger == nil {
		panic("test: no ledger tracked for " + key)
	}
	approve(cur, ledger, owner, amount)
}
