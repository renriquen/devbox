package main

import (
	"bytes"
	"encoding/xml"
	"errors"
	"fmt"
	"io"
	"strings"
)

// The SVG the app's reader (IconSVG in Sources/Devbox/DesignSystem/Icons)
// takes, and nothing more: a root svg on a 24 by 24 viewBox, groups and
// basic shapes painted by fill and stroke. A script, a style, an image, a
// link, an entity or text is refused.
var (
	svgElements = map[string]bool{
		"svg": true, "g": true, "path": true, "circle": true, "ellipse": true, "rect": true,
		"line": true, "polyline": true, "polygon": true,
	}
	svgAttributes = map[string]bool{
		"xmlns": true, "width": true, "height": true, "viewBox": true, "class": true, "fill": true,
		"stroke": true, "stroke-width": true, "stroke-linecap": true, "stroke-linejoin": true,
		"fill-rule": true, "clip-rule": true, "transform": true, "d": true, "cx": true, "cy": true,
		"r": true, "rx": true, "ry": true, "x": true, "y": true, "x1": true, "y1": true, "x2": true,
		"y2": true, "points": true,
	}
)

func checkSVG(data []byte) error {
	if !isText(data) {
		return errors.New("not text")
	}
	dec := xml.NewDecoder(bytes.NewReader(data))
	dec.Strict = true
	depth := 0
	roots := 0
	for {
		tok, err := dec.RawToken()
		if err == io.EOF {
			break
		}
		if err != nil {
			return err
		}
		switch t := tok.(type) {
		case xml.StartElement:
			name := t.Name.Local
			if t.Name.Space != "" || !svgElements[name] {
				return fmt.Errorf("element %s", qualified(t.Name))
			}
			if depth == 0 {
				if name != "svg" || roots > 0 {
					return fmt.Errorf("the root is %s", name)
				}
				roots++
			} else if name == "svg" {
				return errors.New("a nested svg")
			}
			for _, a := range t.Attr {
				if a.Name.Space != "" || !svgAttributes[a.Name.Local] {
					return fmt.Errorf("attribute %s on %s", qualified(a.Name), name)
				}
				if name == "svg" && a.Name.Local == "viewBox" && strings.Join(strings.Fields(a.Value), " ") != "0 0 24 24" {
					return fmt.Errorf("viewBox %q", a.Value)
				}
				if strings.Contains(strings.ToLower(a.Value), "url(") {
					return fmt.Errorf("a reference in %s", a.Name.Local)
				}
			}
			if name == "svg" && !hasAttr(t, "viewBox") {
				return errors.New("no viewBox")
			}
			depth++
		case xml.EndElement:
			depth--
		case xml.CharData:
			if len(bytes.TrimSpace(t)) > 0 {
				return errors.New("text content")
			}
		case xml.Comment:
		case xml.ProcInst:
			if t.Target != "xml" {
				return fmt.Errorf("processing instruction %s", t.Target)
			}
		case xml.Directive:
			return errors.New("a directive (DOCTYPE or entity)")
		}
	}
	if roots != 1 || depth != 0 {
		return errors.New("not one svg element")
	}
	return nil
}

func hasAttr(t xml.StartElement, name string) bool {
	for _, a := range t.Attr {
		if a.Name.Local == name {
			return true
		}
	}
	return false
}

func qualified(n xml.Name) string {
	if n.Space == "" {
		return n.Local
	}
	return n.Space + ":" + n.Local
}
