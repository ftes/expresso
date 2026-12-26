# `audio` element

The `audio` element plays a sound file in a slide. The document holds each file one time,
and the sound plays in the present view at the steps of the element.

```elixir
slide "the signal" do
  audio "chime.ogg" do
    title "The chime of a machine that stops"
    at from: 2
  end
end
```

`Expresso.Builder` takes the same options, such as
`audio("chime.ogg", title: "The chime", loop: true)`.

## Options

| Option | Value | Effect |
| --- | --- | --- |
| The first argument | The path of a `.mp3`, `.m4a`, `.ogg`, `.oga` or `.wav` file | The sound. A path is relative to [the root option](root-option.md) of the deck, or to the working directory of the command. |
| `title` | A string, required | The name of the sound for a screen reader. The handout view and paper show it with a note symbol. |
| `loop` | `true` or `false` | Play the sound again from the start at its end. The default is `false`. |
| `controls` | `true` or `false` | Show the controls of the browser on the slide. The default is `false`. |
| `external` | `true` or `false` | Keep the file next to the document, in place of a data URI in the document. The default is [the external option](external-option.md) of the deck, or `false`. See "File". |
| `class` | CSS class names | See [the class option](class-option.md). |
| `morph` | A string | A key of the morph. See [the morph option](morph-option.md). |

The element also takes the overlay options, such as `at` and `effect`. See
[the overlay options](overlay-options.md).

The compiler gives an error for a path with a different extension and for an address. The
render gives an error for a file that it cannot read. It also gives an error for a sound
with `external true` when the output is the standard output. The document then has no
directory for the copy of the file.

## When the sound plays

| View | The sound |
| --- | --- |
| The present view | The sound plays while its slide shows and the element shows at the current step. It starts from the start each time that its slide shows. A sound without `loop` plays one time: a later step does not play it again. |
| A black screen, the menu, the overview | The sound pauses. It goes on from the same time when the slide shows again. |
| The speaker view, the handout view and paper | No sound plays. The handout view and paper show the title with a note symbol. |

A browser plays a sound only after the first key or click of the presenter in the document.
The browser thus refuses a sound of the first slide, and the sound stays paused. The deck
tries the sound again at each later key that changes the step, the view or the screen,
but only while the sound shows. A sound on a later slide starts when its step shows.

The first key can hide the sound before the deck tries again. Then the sound plays only
when it shows again. Two examples are:

- A sound on a first slide with one step: the first key goes to the next slide.
- A sound that shows only at the first step: the first key goes to the next step.

To play such a sound, press `b` two times before any other key. The first `b` lets the
browser play sound, and the second `b` shows the slide and starts the sound.

## Controls

Without `controls`, the present view shows nothing in the place of the element. With
`controls true`, the slide shows the controls of the browser. The sound still plays at its
step, and the presenter can pause it, play it again or change its volume. A pause from
the controls stays after a step and after a black screen, the menu or the overview. A
click on the controls goes to the controls, and not to the presenter.

The next key depends on how you went to the controls:

| You used | The next key |
| --- | --- |
| A mouse, a pen or a finger | Each key goes to the presenter, so `Space` shows the next step. |
| `Tab` | `Space`, `Enter` and the arrow keys go to the controls. Each other key goes to the presenter, so `j` shows the next step. |

These rules also apply:

- While the menu of the controls is open, the menu gets each key. The button with three dots
  opens this menu in Chromium.
- In Chromium, the first `Tab` goes to the controls as a whole, and the next `Tab` goes to a
  button inside them. While such a button has the focus, the browser gives no key to the
  presenter. Press `Tab` until the focus is outside the controls.
- After `Tab` moved the focus to the controls, a click on them does not take the focus away.
  Press `Tab` until the focus is outside the controls, or click on the slide.
- After a click on the controls, the next `Tab` in Chromium goes to a button inside them.
- In WebKit, `Space` and the arrow keys have no effect after the first `Tab`. Press `Tab`
  again to go to a button inside the controls.
- The controls lose the focus at a step that hides the sound, and at a black screen, the
  menu and the overview.

## File

The document holds each file one time, as a data URI, so a long sound makes a large
document. Two elements with the same path share the file. A short sound in the Ogg format
is the smallest, and an MP3 file plays in each browser. The watch mode renders the deck
again after a change to the file.

With `external true`, the document does not hold the file. The render writes a copy of
the file into a directory next to the output file, such as `talk_files/` for `talk.html`.
The element `expresso-audios` holds the relative address of the copy, such as
`talk_files/bell-3e700d6d.wav`. The browser then asks for the file only when the sound
plays first.

The rules are the rules of a video. See
[A file next to the document](video-element.md#a-file-next-to-the-document). For the
settings of a web host, see
[Put a deck on a web host](../how-to/put-a-deck-on-a-web-host.md).
