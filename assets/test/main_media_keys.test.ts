import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";

// The present view of a deck with four slides. The tests run in sequence on
// the same page, and each test leaves slide 1 on the screen.
const page = fakePage([1, 1, 1, 1]);
const { body, slides } = page;
const slide = () =>
  slides.findIndex((each) => each.style.display === "flex") + 1;

before(async () => {
  await import("../src/main.ts");
});

// A fake element of the page that matches each selector of a list, as a part
// of a list of selectors. It counts the calls of `blur`.
function fake(...selectors: string[]) {
  const self = {
    blurs: 0,
    matches: (selector: string) =>
      selector.split(/,\s*/).some((each) => selectors.includes(each)),
    closest: (selector: string) => (self.matches(selector) ? self : null),
    blur: () => {
      self.blurs += 1;
    },
  };
  return self;
}

// The keys that the controls of a sound or of a video use.
const OPERATE = [
  " ",
  "Enter",
  "ArrowLeft",
  "ArrowRight",
  "ArrowUp",
  "ArrowDown",
];

test("after Tab, the space bar, Enter and the arrow keys go to the controls", () => {
  for (const selector of ["audio[controls]", "video[controls]"]) {
    const medium = fake(selector);
    page.tab(medium);
    for (const key of OPERATE) {
      assert.equal(page.press({ key, target: medium }), false, key);
      assert.equal(slide(), 1, key);
    }
  }
});

test("a medium with the focus of the browser needs no Tab", () => {
  const medium = fake("audio[controls]", ":focus");
  assert.equal(page.press({ key: " ", target: medium }), false);
  assert.equal(slide(), 1);
});

test("after Tab, each other key on the controls goes to the presenter", () => {
  const medium = fake("audio[controls]");
  page.tab(medium);
  assert.equal(page.press({ key: "j", target: medium }), true);
  assert.equal(slide(), 2);
  assert.equal(page.press({ key: "PageDown", target: medium }), true);
  assert.equal(slide(), 3);
  assert.equal(page.press({ key: "b", target: medium }), true);
  assert.equal(body.dataset.blank, "true");
  page.press({ key: "b", target: medium });
  assert.equal(page.press({ key: "k", target: medium }), true);
  assert.equal(slide(), 2);
  page.press("Home");
});

// Firefox keeps the focus on the controls after a click, and it does not tell
// the document about this focus.
test("with no Tab, each key on the controls goes to the presenter", () => {
  const medium = fake("audio[controls]");
  assert.equal(page.press({ key: "ArrowRight", target: medium }), true);
  assert.equal(slide(), 2);

  // The focus went away from the medium after `Tab`, and a click gave it back.
  page.tab(medium);
  page.press({ key: "k", target: fake() });
  assert.equal(page.press({ key: "ArrowRight", target: medium }), true);
  assert.equal(slide(), 2);
  page.press("Home");
});

test("after Tab, a medium with no controls does not keep a key", () => {
  const medium = fake("audio", ":focus");
  page.tab(medium);
  assert.equal(page.press({ key: "ArrowRight", target: medium }), true);
  assert.equal(slide(), 2);
  page.press("Home");
});

test("a press of a pointer on the controls does not leave the focus there", () => {
  for (const selector of ["audio[controls]", "video[controls]"]) {
    const medium = fake(selector, ":active:focus-within");
    page.focus(medium);
    assert.equal(medium.blurs, 1);
  }
});

test("the focus stays after Tab, in the menu of the controls and on each other element", () => {
  const elements = [
    fake("audio[controls]"),
    fake("video[controls]", ":focus"),
    fake("audio", ":active:focus-within"),
    fake("a", ":active:focus-within"),
  ];
  for (const each of elements) {
    page.focus(each);
    assert.equal(each.blurs, 0);
  }
});
