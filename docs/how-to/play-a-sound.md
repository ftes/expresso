# Play a sound

This guide shows how to play a sound file in a slide, such as a signal or a short clip of
speech. For each option, see [The audio element](../reference/audio-element.md).

## Play a sound with controls

Write an `audio` element with the path of a sound file and a `title`. The sound plays while
its slide shows. The `controls` option shows the controls of the browser, so you can pause
the sound or play it again:

```elixir
defmodule Examples.Audio do
  use Expresso

  slide "the signal" do
    heading "The signal"

    text_box do
      text_area do
        text "Each machine of the line plays this chime when it stops."
      end
    end

    audio "examples/animations/chime.ogg" do
      title "The chime of a machine that stops"
      controls true
    end
  end
end

Examples.Audio
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/audio-dark.png">
  <img alt="The text of the slide, and the controls of the sound at the bottom" src="https://raw.githubusercontent.com/rellen/expresso/media/audio.png">
</picture>

After a click on the controls, each key goes to the presenter, so you can continue the talk
at once. With only a keyboard, press `Tab` to go to the controls, and then press `Space` to
play or pause the sound. See [Controls](../reference/audio-element.md#controls).

A browser plays a sound only after the first key or click in the document. A sound on the
first slide therefore starts at the first key that does not hide it. On a first slide with
one step, the first key goes to the next slide, and the sound does not play. Press `b` two
times before any other key: the first `b` lets the browser play sound, and the second `b`
starts it. [The reference](../reference/audio-element.md#when-the-sound-plays) gives the
rules.

## Start a sound at a step

Give the element an `at` option. Without `controls`, the slide shows nothing in the place
of the sound, so the sound and the text of the same step start together:

```elixir
defmodule Examples.AudioAt do
  use Expresso

  slide "the stop" do
    heading "The stop"

    text_box do
      text_area do
        text "The line runs."
      end
    end

    text_box do
      at from: 2

      text_area do
        text "A machine stops, and the chime plays."
      end
    end

    audio "examples/animations/chime.ogg" do
      at from: 2
      title "The chime of a machine that stops"
    end
  end
end

Examples.AudioAt
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/audio-at-dark.gif">
  <img alt="The second text shows at step 2, when the chime plays" src="https://raw.githubusercontent.com/rellen/expresso/media/audio-at.gif">
</picture>

## Show the sound in the handout view

The handout view and paper cannot play a sound. Each of their pages shows the title of the
sound with a note symbol. Press `p` to see the handout view:

```elixir
defmodule Examples.AudioHandout do
  use Expresso

  slide "the signal" do
    heading "The signal"
    notes "Play the chime, then ask what it means."

    audio "examples/animations/chime.ogg" do
      title "The chime of a machine that stops"
    end
  end
end

Examples.AudioHandout
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/audio-handout-dark.png">
  <img alt="The page of the handout view shows the title of the chime and the notes" src="https://raw.githubusercontent.com/rellen/expresso/media/audio-handout.png">
</picture>

## Make a small sound file

The document holds each sound file as a data URI, so a long or a large file makes a large
document. Use these steps to make a small file from a recording, such as `clip.wav`:

1. Cut the sound to the part that you need. This command also makes it one channel:

   ```sh
   ffmpeg -i clip.wav -ss 0 -t 5 -ac 1 -c:a libvorbis -q:a 2 clip.ogg
   ```

2. Make an MP3 file in place of the Ogg file if a browser of the talk cannot play Ogg:

   ```sh
   ffmpeg -i clip.wav -ss 0 -t 5 -ac 1 -b:a 64k clip.mp3
   ```
