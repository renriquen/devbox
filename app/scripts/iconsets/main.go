// Command iconsets vendors the app's icon set (scripts/icon-sets). The
// manifest, app/Sources/Devbox/Resources/Icons/icons.json, pins the set's
// npm package and names the glyph for every icon word; this writes exactly
// those glyphs into <folder>/<name>.svg beside it, with the set's LICENSE,
// and removes any SVG the manifest no longer names. With -check it fetches
// and compares instead, writing nothing, and fails on any difference.
//
// Downloads are untrusted: the set is fetched into a fresh temporary
// directory, every SVG must be a plain icon (svgcheck.go) before anything
// is written, and the folder is replaced whole.
package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

type source struct {
	Package string `json:"package"`
	Version string `json:"version"`
	// SVG is the path of one glyph's file in the package, {name} for its
	// name.
	SVG  string `json:"svg,omitempty"`
	File string `json:"file,omitempty"`
}

type manifest struct {
	Folder        string            `json:"folder"`
	Title         string            `json:"title"`
	License       string            `json:"license"`
	Source        source            `json:"source"`
	LicenseSource source            `json:"licenseSource"`
	Glyphs        map[string]string `json:"glyphs"`
}

var (
	nameRE    = regexp.MustCompile(`^[a-z0-9]+(-[a-z0-9]+)*$`)
	versionRE = regexp.MustCompile(`^[0-9]+\.[0-9]+\.[0-9]+$`)
	packageRE = regexp.MustCompile(`^(@[a-z0-9-]+/)?[a-z0-9-]+$`)
)

const maxFile = 1 << 20

// missingWord is the word the app draws in place of any word without a
// glyph, so the manifest must always name its glyph.
const missingWord = "bug"

func main() {
	log.SetFlags(0)
	log.SetPrefix("icon-sets: ")
	path := flag.String("manifest", "Sources/Devbox/Resources/Icons/icons.json", "the pin and the glyphs")
	check := flag.Bool("check", false, "compare with the folder instead of writing it")
	flag.Parse()
	m, err := load(*path)
	if err != nil {
		log.Fatal(err)
	}
	files, err := fetchSet(m, http.DefaultClient)
	if err != nil {
		log.Fatalf("%s: %v", m.Folder, err)
	}
	dir := filepath.Join(filepath.Dir(*path), m.Folder)
	if *check {
		if diff := compare(dir, files); diff != "" {
			log.Printf("%s: %s", m.Folder, diff)
			os.Exit(1)
		}
		log.Printf("%s: current (%d files)", m.Folder, len(files))
		return
	}
	if err := replace(dir, files); err != nil {
		log.Fatalf("%s: %v", m.Folder, err)
	}
	log.Printf("%s: %d files from %s@%s", m.Folder, len(files), m.Source.Package, m.Source.Version)
}

func load(path string) (manifest, error) {
	var m manifest
	raw, err := os.ReadFile(path)
	if err != nil {
		return m, err
	}
	dec := json.NewDecoder(bytes.NewReader(raw))
	if err := dec.Decode(&m); err != nil {
		return m, fmt.Errorf("%s: %w", path, err)
	}
	if !nameRE.MatchString(m.Folder) {
		return m, fmt.Errorf("folder %q: not a folder name", m.Folder)
	}
	for _, src := range []source{m.Source, m.LicenseSource} {
		if !packageRE.MatchString(src.Package) || !versionRE.MatchString(src.Version) {
			return m, fmt.Errorf("%q@%q is not a pinned package", src.Package, src.Version)
		}
	}
	if !strings.Contains(m.Source.SVG, "{name}") {
		return m, errors.New("source.svg names no {name}")
	}
	if m.LicenseSource.File == "" {
		return m, errors.New("licenseSource names no file")
	}
	for word, glyph := range m.Glyphs {
		if !nameRE.MatchString(glyphFile(glyph)) {
			return m, fmt.Errorf("%s: %q is not a glyph name", word, glyph)
		}
	}
	if m.Glyphs[missingWord] == "" {
		return m, fmt.Errorf("no glyph for %q, the mark drawn for a word without one", missingWord)
	}
	return m, nil
}

// glyphFile is the file a manifest glyph draws from: a name ending in
// +fill is that glyph filled in by the app.
func glyphFile(glyph string) string { return strings.TrimSuffix(glyph, "+fill") }

// fetchSet downloads the set's glyphs and license into a fresh temporary
// directory and returns them by file name once every one has passed.
func fetchSet(m manifest, client *http.Client) (map[string][]byte, error) {
	tmp, err := os.MkdirTemp("", "devbox-icon-sets-")
	if err != nil {
		return nil, err
	}
	defer os.RemoveAll(tmp)
	get := func(pkg, version, file string) ([]byte, error) {
		url := fmt.Sprintf("https://cdn.jsdelivr.net/npm/%s@%s/%s", pkg, version, file)
		local := filepath.Join(tmp, strings.ReplaceAll(pkg+"@"+version+"/"+file, "/", "_"))
		if err := download(client, url, local, maxFile); err != nil {
			return nil, err
		}
		return os.ReadFile(local)
	}
	glyphs := map[string]bool{}
	for _, g := range m.Glyphs {
		glyphs[glyphFile(g)] = true
	}
	out := map[string][]byte{}
	license, err := get(m.LicenseSource.Package, m.LicenseSource.Version, m.LicenseSource.File)
	if err != nil {
		return nil, err
	}
	if !isText(license) {
		return nil, errors.New("the license is not plain text")
	}
	out["LICENSE"] = license
	for name := range glyphs {
		svg, err := get(m.Source.Package, m.Source.Version, strings.ReplaceAll(m.Source.SVG, "{name}", name))
		if err != nil {
			return nil, err
		}
		out[name+".svg"] = svg
	}
	for file, data := range out {
		if !strings.HasSuffix(file, ".svg") {
			continue
		}
		if err := checkSVG(data); err != nil {
			return nil, fmt.Errorf("%s: %w", file, err)
		}
	}
	return out, nil
}

func download(client *http.Client, url, to string, limit int64) error {
	c := *client
	c.Timeout = 2 * time.Minute
	res, err := c.Get(url)
	if err != nil {
		return err
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return fmt.Errorf("%s: %s", url, res.Status)
	}
	data, err := io.ReadAll(io.LimitReader(res.Body, limit+1))
	if err != nil {
		return err
	}
	if int64(len(data)) > limit {
		return fmt.Errorf("%s: larger than %d bytes", url, limit)
	}
	return os.WriteFile(to, data, 0o600)
}

func isText(data []byte) bool {
	return !bytes.ContainsAny(data, "\x00\x1b") && len(bytes.TrimSpace(data)) > 0
}

// compare lists how dir differs from files, by path in it (slashes).
func compare(dir string, files map[string][]byte) string {
	var diffs []string
	seen := map[string]bool{}
	err := filepath.WalkDir(dir, func(p string, e os.DirEntry, err error) error {
		if err != nil || e.IsDir() {
			return err
		}
		rel, err := filepath.Rel(dir, p)
		if err != nil {
			return err
		}
		name := filepath.ToSlash(rel)
		seen[name] = true
		want, ok := files[name]
		if !ok {
			diffs = append(diffs, name+" is not in the manifest")
			return nil
		}
		have, err := os.ReadFile(p)
		if err != nil || !bytes.Equal(have, want) {
			diffs = append(diffs, name+" differs")
		}
		return nil
	})
	if err != nil {
		return err.Error()
	}
	for name := range files {
		if !seen[name] {
			diffs = append(diffs, name+" is missing")
		}
	}
	sort.Strings(diffs)
	return strings.Join(diffs, ", ")
}

// replace writes files as dir's whole contents: into a sibling first,
// then swapped in, so a failure leaves the old folder.
func replace(dir string, files map[string][]byte) error {
	staging := dir + ".new"
	if err := os.RemoveAll(staging); err != nil {
		return err
	}
	if err := os.MkdirAll(staging, 0o755); err != nil {
		return err
	}
	for name, data := range files {
		to := filepath.Join(staging, filepath.FromSlash(name))
		if err := os.MkdirAll(filepath.Dir(to), 0o755); err != nil {
			return err
		}
		if err := os.WriteFile(to, data, 0o644); err != nil {
			return err
		}
	}
	if err := os.RemoveAll(dir); err != nil {
		return err
	}
	return os.Rename(staging, dir)
}
