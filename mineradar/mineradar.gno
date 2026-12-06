// Package mineradar is MineRadar: an on-chain registry of newly launched
// proof-of-work mining projects, deployed as a realm on Gno.land.
//
// It is built for miners and mining researchers (and the author's own
// CPU/GPU mining channel): every entry records the coin, its consensus
// algorithm, launch date, block reward, mining software and pool links, and
// a primary source, plus whether the listing has been verified from that
// primary source. Anyone can read the registry; only the realm admin
// (the deployer, transferable) can add, verify, unverify or remove entries.
//
// The realm renders itself as a Markdown board via Render(), so the whole
// registry is browsable on gnoweb with no wallet and no frontend.
//
// Caller authentication follows docs/resources/gno-interrealm.md: mutating
// functions are crossing functions and identify the caller through
// cur.Previous() (the direct caller), never through tx-origin. The only
// tx-origin use is init(), which captures the deployer as admin.
package mineradar

import (
	"strconv"
	"strings"

	"chain/runtime/unsafe"
)

// Launch is one newly launched PoW mining project.
type Launch struct {
	ID          int
	Name        string // e.g. "ExampleCoin"
	Ticker      string // e.g. "EXC" (stored upper-case)
	Algo        string // e.g. "sha256" (stored lower-case)
	GenesisDate string // YYYY-MM-DD, the launch / genesis date
	BlockReward string // e.g. "50 EXC" (free-form, as announced)
	SoftwareURL string // mining software download / repo (may be empty)
	PoolURL     string // mining pool (may be empty: not every launch has one yet)
	SourceURL   string // PRIMARY SOURCE: announcement, repo or docs (required)
	Verified    bool   // true once the admin verified the entry from SourceURL
	AddedBy     address
}

var (
	admin    address
	launches map[int]Launch
	nextID   int
)

// maxLaunches bounds on-chain state so the registry cannot grow without limit.
const maxLaunches = 1000

func init() {
	admin = unsafe.OriginCaller()
	launches = make(map[int]Launch)
	nextID = 1
}

// Admin returns the address allowed to add, verify, unverify, remove and
// transfer administration of the registry.
func Admin() address {
	return admin
}

// Count returns the number of launches currently in the registry.
func Count() int {
	return len(launches)
}

// VerifiedCount returns the number of launches marked verified.
func VerifiedCount() int {
	n := 0
	for _, l := range launches {
		if l.Verified {
			n++
		}
	}
	return n
}

// GetLaunch returns the launch with the given id, and whether it exists.
func GetLaunch(id int) (Launch, bool) {
	l, ok := launches[id]
	return l, ok
}

// ListLaunches returns every launch, newest first.
func ListLaunches() []Launch {
	out := make([]Launch, 0, len(launches))
	for id := nextID - 1; id >= 1; id-- {
		if l, ok := launches[id]; ok {
			out = append(out, l)
		}
	}
	return out
}

// ListByAlgo returns launches for one consensus algorithm, newest first.
// The match is case-insensitive ("SHA256", "sha256" and "Sha256" all match).
func ListByAlgo(algo string) []Launch {
	algo = strings.ToLower(strings.TrimSpace(algo))
	all := ListLaunches()
	out := make([]Launch, 0)
	for _, l := range all {
		if l.Algo == algo {
			out = append(out, l)
		}
	}
	return out
}

// ListVerified returns only the launches marked verified, newest first.
func ListVerified() []Launch {
	all := ListLaunches()
	out := make([]Launch, 0)
	for _, l := range all {
		if l.Verified {
			out = append(out, l)
		}
	}
	return out
}

// AddLaunch records a new PoW launch and returns its id. Admin only.
// Panics on bad input, on a full registry, or when called by a non-admin.
func AddLaunch(cur realm, name, ticker, algo, genesisDate, blockReward, softwareURL, poolURL, sourceURL string) int {
	mustBeAdmin(cur)
	if len(launches) >= maxLaunches {
		panic("mineradar: registry is full")
	}
	name = strings.TrimSpace(name)
	ticker = strings.ToUpper(strings.TrimSpace(ticker))
	algo = strings.ToLower(strings.TrimSpace(algo))
	genesisDate = strings.TrimSpace(genesisDate)
	blockReward = strings.TrimSpace(blockReward)
	softwareURL = strings.TrimSpace(softwareURL)
	poolURL = strings.TrimSpace(poolURL)
	sourceURL = strings.TrimSpace(sourceURL)
	if name == "" || len(name) > 80 {
		panic("mineradar: name must be 1-80 characters")
	}
	if ticker == "" || len(ticker) > 12 {
		panic("mineradar: ticker must be 1-12 characters")
	}
	if algo == "" || len(algo) > 40 {
		panic("mineradar: algo must be 1-40 characters")
	}
	if !validDate(genesisDate) {
		panic("mineradar: genesisDate must be YYYY-MM-DD")
	}
	if blockReward == "" || len(blockReward) > 40 {
		panic("mineradar: blockReward must be 1-40 characters")
	}
	if softwareURL != "" && !validURL(softwareURL) {
		panic("mineradar: softwareURL must start with http:// or https://")
	}
	if poolURL != "" && !validURL(poolURL) {
		panic("mineradar: poolURL must start with http:// or https://")
	}
	if sourceURL == "" || !validURL(sourceURL) {
		panic("mineradar: sourceURL is required and must start with http:// or https://")
	}
	id := nextID
	nextID++
	launches[id] = Launch{
		ID:          id,
		Name:        name,
		Ticker:      ticker,
		Algo:        algo,
		GenesisDate: genesisDate,
		BlockReward: blockReward,
		SoftwareURL: softwareURL,
		PoolURL:     poolURL,
		SourceURL:   sourceURL,
		Verified:    false,
		AddedBy:     cur.Previous().Address(),
	}
	return id
}

// VerifyLaunch marks a launch verified from its primary source. Admin only.
func VerifyLaunch(cur realm, id int) {
	mustBeAdmin(cur)
	l := mustGet(id)
	l.Verified = true
	launches[id] = l
}

// UnverifyLaunch clears the verified mark on a launch. Admin only.
func UnverifyLaunch(cur realm, id int) {
	mustBeAdmin(cur)
	l := mustGet(id)
	l.Verified = false
	launches[id] = l
}

// RemoveLaunch deletes a launch from the registry. Admin only.
func RemoveLaunch(cur realm, id int) {
	mustBeAdmin(cur)
	mustGet(id)
	delete(launches, id)
}

// TransferAdmin hands administration of the registry to another address.
// Admin only. Use this to move control to your own funded address after
// deploying from a throwaway deployer key.
func TransferAdmin(cur realm, newAdmin address) {
	mustBeAdmin(cur)
	if newAdmin == "" {
		panic("mineradar: new admin must not be the zero address")
	}
	admin = newAdmin
}

// Render renders the registry as Markdown for gnoweb.
//   - "" (or "/") lists every launch, newest first.
//   - "/verified" lists verified launches only.
//   - "/algo/<algo>" lists launches for one algorithm.
//   - "/<id>" shows one launch in detail.
//
// Per docs/resources/gno-security-guide.md, Render input is
// attacker-controlled: every user-supplied string is passed through
// escapeMD before it reaches the Markdown output, so a crafted launch
// name or URL cannot inject links, headers or HTML.
func Render(path string) string {
	path = strings.Trim(path, "/")
	switch {
	case path == "" || path == "index":
		return renderList("All launches", ListLaunches())
	case path == "verified":
		return renderList("Verified launches", ListVerified())
	case strings.HasPrefix(path, "algo/"):
		algo := strings.TrimPrefix(path, "algo/")
		return renderList("Launches: "+escapeMD(algo), ListByAlgo(algo))
	default:
		id, err := strconv.Atoi(path)
		if err != nil {
			return "# MineRadar\n\nUnknown page. See the [full list](/) or [verified launches](/verified)."
		}
		l, ok := launches[id]
		if !ok {
			return "# MineRadar\n\nNo launch with id " + path + "."
		}
		return renderDetail(l)
	}
}

func renderList(title string, list []Launch) string {
	out := "# MineRadar — " + title + "\n\n"
	out += "On-chain registry of newly launched proof-of-work mining projects. "
	out += "Entries are verified from their primary source before being marked ✅.\n\n"
	out += "Total: " + strconv.Itoa(len(list)) + " launch(es) · "
	out += "verified: " + strconv.Itoa(VerifiedCount()) + "\n\n"
	if len(list) == 0 {
		return out + "_No launches yet._\n"
	}
	for _, l := range list {
		mark := "⏳ unverified"
		if l.Verified {
			mark = "✅ verified"
		}
		out += "## " + escapeMD(l.Name) + " (" + escapeMD(l.Ticker) + ") — " + mark + "\n\n"
		out += "- Algo: " + escapeMD(l.Algo) + "\n"
		out += "- Genesis: " + escapeMD(l.GenesisDate) + "\n"
		out += "- Block reward: " + escapeMD(l.BlockReward) + "\n"
		if l.SoftwareURL != "" {
			out += "- Software: " + escapeMD(l.SoftwareURL) + "\n"
		}
		if l.PoolURL != "" {
			out += "- Pool: " + escapeMD(l.PoolURL) + "\n"
		}
		out += "- Source: " + escapeMD(l.SourceURL) + "\n"
		out += "- Detail: [launch #" + strconv.Itoa(l.ID) + "](/" + strconv.Itoa(l.ID) + ")\n\n"
	}
	return out
}

func renderDetail(l Launch) string {
	mark := "⏳ unverified"
	if l.Verified {
		mark = "✅ verified"
	}
	out := "# " + escapeMD(l.Name) + " (" + escapeMD(l.Ticker) + ") — " + mark + "\n\n"
	out += "- Launch id: " + strconv.Itoa(l.ID) + "\n"
	out += "- Algo: " + escapeMD(l.Algo) + "\n"
	out += "- Genesis: " + escapeMD(l.GenesisDate) + "\n"
	out += "- Block reward: " + escapeMD(l.BlockReward) + "\n"
	if l.SoftwareURL != "" {
		out += "- Software: " + escapeMD(l.SoftwareURL) + "\n"
	}
	if l.PoolURL != "" {
		out += "- Pool: " + escapeMD(l.PoolURL) + "\n"
	}
	out += "- Source: " + escapeMD(l.SourceURL) + "\n"
	out += "- Added by: " + l.AddedBy.String() + "\n\n"
	out += "[← back to all launches](/)\n"
	return out
}

// mustBeAdmin panics unless the direct caller of this crossing function is
// the admin, calling as a user (not through another realm). See
// docs/resources/gno-interrealm.md: caller identity in a crossing function
// comes from cur.Previous(), never from tx-origin.
func mustBeAdmin(cur realm) {
	prev := cur.Previous()
	if !prev.IsUserCall() || prev.Address() != admin {
		panic("mineradar: only the admin can do that")
	}
}

func mustGet(id int) Launch {
	l, ok := launches[id]
	if !ok {
		panic("mineradar: no launch with that id")
	}
	return l
}

func validDate(s string) bool {
	if len(s) != 10 || s[4] != '-' || s[7] != '-' {
		return false
	}
	for i, c := range s {
		if i == 4 || i == 7 {
			continue
		}
		if c < '0' || c > '9' {
			return false
		}
	}
	return true
}

func validURL(s string) bool {
	return strings.HasPrefix(s, "http://") || strings.HasPrefix(s, "https://")
}

// escapeMD neutralises Markdown injection in user-supplied strings rendered
// by Render: newlines become spaces (no header injection), and link,
// code-span, HTML and escape characters are backslash-escaped.
func escapeMD(s string) string {
	out := ""
	for _, r := range s {
		switch r {
		case '\n', '\r':
			out += " "
		case '[', ']', '(', ')', '`', '<', '>', '\\', '#':
			out += "\\" + string(r)
		default:
			out += string(r)
		}
	}
	return out
}
