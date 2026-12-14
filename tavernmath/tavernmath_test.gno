package tavernmath

import "testing"

func expectPanic(t *testing.T, name string, fn func()) {
	t.Helper()
	defer func() {
		if recover() == nil {
			t.Errorf("%s: expected panic", name)
		}
	}()
	fn()
}

func TestMulDiv(t *testing.T) {
	cases := []struct{ a, b, den, want int64 }{
		{100, 100, 100, 100},
		{1_000_000, 1_000_000, 3, 333_333_333_333},
		// product overflows int64, quotient fits: 128-bit path
		{4_000_000_000_000, 4_000_000_000_000, 4_000_000_000_000, 4_000_000_000_000},
		{-100, 3, 2, -150},
		{0, 999, 7, 0},
	}
	for _, c := range cases {
		if got := MulDiv(c.a, c.b, c.den); got != c.want {
			t.Errorf("MulDiv(%d,%d,%d)=%d want %d", c.a, c.b, c.den, got, c.want)
		}
	}
	expectPanic(t, "zero den", func() { MulDiv(1, 1, 0) })
	expectPanic(t, "overflow", func() { MulDiv(1<<62, 1<<62, 1) })
}

func TestGetAmountOut(t *testing.T) {
	// pool 1_000_000 / 1_000_000, swap 10_000 in.
	// fee = 30, after-fee 9_970, out = 9970*1e6/(1e6+9970) = 9871 (floor)
	if got := GetAmountOut(10_000, 1_000_000, 1_000_000); got != 9871 {
		t.Errorf("GetAmountOut=%d want 9871", got)
	}
	// k must not decrease after swap when full amountIn joins reserve
	amountIn := int64(50_000)
	out := GetAmountOut(amountIn, 2_000_000, 500_000)
	kBefore := int64(2_000_000) * 500_000
	kAfter := (2_000_000 + amountIn) * (500_000 - out)
	if kAfter < kBefore {
		t.Errorf("k decreased: %d < %d", kAfter, kBefore)
	}
	expectPanic(t, "zero in", func() { GetAmountOut(0, 1, 1) })
	expectPanic(t, "zero reserve", func() { GetAmountOut(1, 0, 1) })
}

func TestQuoteAndShares(t *testing.T) {
	if got := Quote(100, 1_000, 4_000); got != 400 {
		t.Errorf("Quote=%d want 400", got)
	}
	// first deposit: shares == amountA
	if got := SharesForDeposit(777, 123, 0, 0, 0); got != 777 {
		t.Errorf("first shares=%d want 777", got)
	}
	// proportional: reserves 1000/4000 total 1000, deposit 100/400 -> 100
	if got := SharesForDeposit(100, 400, 1_000, 4_000, 1_000); got != 100 {
		t.Errorf("shares=%d want 100", got)
	}
	// imbalanced deposit mints the smaller side: 100/200 -> min(100,50)=50
	if got := SharesForDeposit(100, 200, 1_000, 4_000, 1_000); got != 50 {
		t.Errorf("imbalanced shares=%d want 50", got)
	}
	a, b := AmountsForShares(250, 1_000, 4_000, 1_000)
	if a != 250 || b != 1_000 {
		t.Errorf("AmountsForShares=(%d,%d) want (250,1000)", a, b)
	}
	expectPanic(t, "shares>total", func() { AmountsForShares(2, 1, 1, 1) })
}

func TestSpotPriceScaled(t *testing.T) {
	if got := SpotPriceScaled(1_000, 4_000, 1_000_000); got != 4_000_000 {
		t.Errorf("spot=%d want 4000000", got)
	}
}
