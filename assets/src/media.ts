// The media of the video element and of the audio element.
//
// The renderer writes no source into a `video` or an `audio` element, because
// the document holds a copy of each slide for the present view and one for
// each page of the handout view. It writes the number of the element into a
// data attribute, such as `data-video`, and each file once, as a data URI,
// into a JSON element, such as `expresso-videos`. `Expresso.Media` makes them.
//
// A player runs after each change of the state. A medium plays only in the
// present view, while its slide shows and the element shows at the current
// step. A black screen, the menu and the overview pause it. A medium gets its
// source the first time that it plays. When its slide shows again, it starts
// again from the start at the first step where it shows. `video.ts` and
// `audio.ts` make a player each.
//
// A player starts a medium only at the start of its slide, at the first step
// where it shows, and after the player paused it. The wrap of `loop` on a
// deck with one slide is a new visit for a medium that is paused. A medium that ended, or that
// the presenter paused with the controls, stays paused at a later step.

// The part of a media element that this module uses. A test gives a fake.
export type Media = {
  dataset: DOMStringMap;
  paused: boolean;
  currentTime: number;
  src: string;
  closest: (selector: string) => Element | null;
  parentElement: Element | null;
  play: () => Promise<void>;
  pause: () => void;
  blur: () => void;
};

// True when the element and each of its parents with an overlay show at the
// step. The renderer writes the steps of an overlay into `data-on`, such as
// `data-on="2 3"`, and an element without an overlay shows at each step.
export function shows(media: Media, step: number): boolean {
  let element: Element | null = media.closest("[data-on]");
  while (element !== null) {
    const steps = (element.getAttribute("data-on") ?? "").split(" ");
    if (!steps.includes(String(step))) {
      return false;
    }
    element = element.parentElement?.closest("[data-on]") ?? null;
  }
  return true;
}

// True for the error of a `play` promise that a pause or a new source
// interrupted. A browser refuses to play with a `NotAllowedError` or a
// `NotSupportedError`.
function aborted(error: unknown): boolean {
  return (
    typeof error === "object" &&
    error !== null &&
    (error as { name?: unknown }).name === "AbortError"
  );
}

// The function that plays the media of one kind. `slide` is the slide of the
// present view, or null in the speaker view and in the handout view.
// `covered` is true while a black screen, the menu or the overview covers the
// slide: each medium then pauses, and it goes on from the same time after. A
// move to another slide and back starts it again from the start. `wrapped` is
// true for the wrap of `loop` from the last step to the first step: a medium
// that is paused then starts again, also on the same slide.
export type Player = (
  slide: number | null,
  step: number,
  covered: boolean,
  wrapped?: boolean,
) => void;

// Make the player of one kind of media: the id of its JSON element, such as
// `expresso-videos`, and the name of its data attribute, such as `video`.
export function player(list: string, key: string): Player {
  // The data URIs, from the first call. `null` for a document with no such
  // element, which is a deck with none of this kind.
  let sources: readonly string[] | null | undefined;
  // The media that played, so a later call can pause them, and the slide of
  // the last call.
  const started = new Set<Media>();
  let shown: number | null = null;
  // The media that started on the slide that shows. A medium of this set that
  // is paused ended, or the presenter paused it, so a step does not start it.
  const begun = new Set<Media>();
  // The media that the player paused, because a cover, a step or another
  // slide hid them. The player starts them again when they show.
  const held = new Set<Media>();
  // The media that the browser refused to play. The next call tries again.
  const refused = new Set<Media>();

  function read(): readonly string[] | null {
    if (sources === undefined) {
      const element = document.getElementById(list);
      // The list comes after this script in the document, because it holds
      // each file. The browser thus runs the script before it received the
      // list. While the browser reads the document, a list that is not
      // there can still come, so the next call looks again.
      const loading = document.readyState === "loading";
      if (element === null) {
        if (loading) {
          return null;
        }
        sources = null;
        return sources;
      }
      // The renderer writes the list and this script into the same document,
      // so the script trusts the list, as it trusts the program. While the
      // browser reads the document, the element can hold only a part of the
      // list, so the next call reads it again.
      try {
        sources = JSON.parse(element.textContent ?? "[]") as readonly string[];
      } catch (error) {
        if (loading) {
          return null;
        }
        throw error;
      }
    }
    return sources;
  }

  return (slide, step, covered, wrapped = false) => {
    const files = read();
    const section =
      files === null || slide === null || covered
        ? null
        : document.getElementById(`slide-${slide}`);
    const entered = slide !== shown;
    shown = slide;
    if (entered) {
      begun.clear();
    } else if (wrapped && slide !== null && !covered) {
      // The wrap of `loop` from the last step to the first step stays on the
      // same slide in a deck with one slide. It is a new visit for each
      // medium that is paused. A medium that plays goes on.
      for (const medium of Array.from(begun)) {
        if (medium.paused) {
          begun.delete(medium);
        }
      }
    }
    const playing = new Set<Media>();
    if (files !== null && section !== null) {
      const media = section.querySelectorAll(
        `[data-${key}]`,
      ) as unknown as Iterable<Media>;
      for (const medium of Array.from(media)) {
        const source = files[Number(medium.dataset[key])];
        if (source === undefined || !shows(medium, step)) {
          continue;
        }
        if (medium.src === "") {
          medium.src = source;
        } else if (!begun.has(medium)) {
          // The first start in a visit, also at a later step of the slide.
          medium.currentTime = 0;
        }
        playing.add(medium);
        started.add(medium);
        const start =
          !begun.has(medium) || held.has(medium) || refused.has(medium);
        begun.add(medium);
        held.delete(medium);
        refused.delete(medium);
        if (start && medium.paused) {
          // A browser can refuse to play: a file that it cannot decode, or
          // sound before the first key or click of the presenter. The medium
          // then stays paused, and the next change of the state tries again.
          // A pause before the start of the sound also rejects the promise,
          // with an `AbortError`. That is not a refusal: the pause stays.
          medium.play().catch((error: unknown) => {
            if (!aborted(error) && medium.paused && !held.has(medium)) {
              refused.add(medium);
            }
          });
        }
      }
    }
    for (const medium of started) {
      if (playing.has(medium)) {
        continue;
      }
      // The controls of a medium that hides can have the focus. The browser
      // then uses the space bar for them, or it keeps each key.
      medium.blur();
      if (!medium.paused) {
        medium.pause();
        held.add(medium);
      }
    }
  };
}
