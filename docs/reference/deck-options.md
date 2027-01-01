# Deck options

This page lists each option that a deck takes. Write an option in the deck to apply it to
each slide:

```elixir
defmodule MyDeck do
  use Expresso

  name "my deck"
  theme :dracula
  slide_numbers true

  slide do
    heading "Hello"
  end
end
```

| Option | Effect |
| --- | --- |
| `transition :slide` | How each slide comes in: `:fade`, `:slide`, `:zoom`, `:none` or a transition of the `css` option. The default is `:fade`. |
| `morph :named` | Which elements move from one slide to the next: `:auto`, `:named` or `:off`. The default is `:auto`. See [the morph option](morph-option.md). |
| `duration 20` | The length of the talk in minutes. The speaker view then shows the time left and the pace. [The time option](time-option.md) of a slide gives the planned time of its steps. |
| `advance 20_000` | The time of each step in milliseconds. The present view then goes to the next step after that time. A slide can replace it. See [the advance option](advance-option.md). |
| `loop true` | Go from the last step of the talk to the first slide. See [the loop option](advance-option.md#values-of-loop). |
| `progress false` | Hide the progress bar at the start. |
| `scale :fit` | Let the text of a slide grow in a window larger than 1280 by 720 pixels, so a slide looks the same on each screen with the same proportion. The default is `:limit`. See [the scale option](scale-option.md). |
| `slide_numbers true` | Show the number of each slide, such as `3 / 12`. |
| `handout :last` | The pages of the handout view: `:last` or `:all`. |
| `print_notes false` | Leave the notes out of the handout view and of the print. The speaker view shows them. See [The note element](note-element.md). |
| `handout_hidden true` | Show each hidden slide in the handout view and on paper, in its place. The default leaves the hidden slides out. See [the hidden option](hidden-option.md). |
| `reveal_with_slide true` | Show the first child of `reveal` together with its slide, with no step 0. The default is `false`. A slide can replace it. See [the reveal_with_slide option](reveal-with-slide-option.md). |
| `background color: :code_background` | The background of each slide that has no `background` option: an image, a color or a gradient. See [the background option](background-option.md). |
| `description "A talk about supervision trees."` | A summary of the deck for a search engine. See [the description and author options](description-option.md). |
| `author "Ada Lovelace"` | The name of the deck's author, for a search engine. |
| `url "https://example.com/talk/"` | The address of the deck on its host. A link to the deck then gets a preview. See [the url, card, favicon and robots options](link-preview-options.md). |
| `card "card.png"` | The picture of a link preview. It needs the `url` option. The export option `--card card.png` makes the file. |
| `favicon "icon.svg"` | The icon of the browser tab. |
| `robots "noindex"` | The directives for a search engine. |
| `external true` | Keep the file of each image, video and audio element next to the document, in a directory such as `talk_files/`. The default is `false`. See [the external option](external-option.md). |
| `css "deck.css"` | A style sheet, or the path of one. It applies after the theme. |
| `effect`, `speed`, `easing` | The animation of each overlay. See [Animate elements in a slide](../how-to/animate-elements.md). |
| `root __DIR__` | The directory where each relative path of the deck starts. See [the root option](root-option.md). |
| `template MyDeckTemplate` | A module that makes the header and the footer. See [the template option](template-option.md). |
| `slide_template MySlideTemplate` | A module that makes the body of each slide. |
| `lang "de"` | The language of the text in the deck, for a screen reader. The default is `"en"`. See [the lang option](lang-option.md). |
| `dim_contrast 4.5` | The minimum contrast of dimmed text, from 3 to 7. The default is 3. See [the dim_contrast option](dim-contrast-option.md). |
| `dim_graphic_opacity 0.5` | The opacity of a dimmed image, SVG file, embed and video. Without the option, a graphic dims with the opacity of the theme. See [the dim_graphic_opacity option](dim-graphic-opacity-option.md). |
| `math_font :stix` | The font of each `math` element: `:latin_modern`, the default, `:stix`, `:libertinus`, `:noto` or `:system`. A document holds the chosen font only when the deck has a `math` element. See [the math element](math-element.md#math-font). |
| `window :macos` | A frame that looks like a window around each code element, image and embed: `:macos`, `:terminal`, `:plain` or `:none`. The default is `:none`. See [the window option](window-option.md). |
| `icons logo: "assets/logo.svg"` | SVG files of your own for the `icon` element and for `:icon:name:` in a text. See [the icon element](icon-element.md). |
| `theme :dracula` | The colors of the slides and of the code. Each built-in theme meets the contrast minimums of WCAG. `theme dark: :dracula, light: :default` gives two variants. See [the theme option](theme-option.md). |


## Options of a slide

An option on a slide replaces the option of the deck for that slide. The `template` option of a
slide replaces `slide_template`, and its `meta` option gives values of your own to the
templates. The option `reveal_with_slide` of a slide replaces the option of the deck, and a
slide with no option takes the option of the deck.

