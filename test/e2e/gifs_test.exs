defmodule Expresso.E2E.GifsTest do
  use Expresso.E2E, async: false

  import ExUnit.CaptureIO

  alias Expresso.Test.GifDecoder

  test "mix expresso.gifs records a GIF of an example in each color scheme", %{tmp_dir: tmp_dir} do
    output = capture_io(fn -> Mix.Tasks.Expresso.Gifs.run([tmp_dir, "overlay-at"]) end)

    assert output =~ "overlay-at.gif"
    assert output =~ "overlay-at-dark.gif"
    assert tmp_dir |> File.ls!() |> Enum.sort() == ["overlay-at-dark.gif", "overlay-at.gif"]

    # The first frame, then for each of the two keys the 8 frames of a fade of
    # 300 ms and one frame that holds the result. The last frame of a fade
    # shows the result, so the frame that holds the result adds its delay to it.
    fade = List.duplicate(40, 7)

    [light, dark] =
      for name <- ["overlay-at.gif", "overlay-at-dark.gif"] do
        decoded = tmp_dir |> Path.join(name) |> File.read!() |> GifDecoder.decode()
        assert {decoded.width, decoded.height} == {800, 450}
        assert Enum.map(decoded.frames, & &1.delay) == [1200] ++ fade ++ [940] ++ fade ++ [1640]
        decoded
      end

    # The pixel at the top left is the background of the slide: #faf4ed of
    # Rosé Pine Dawn, and #232136 of Rosé Pine Moon.
    assert <<0xFA, 0xF4, 0xED, _rest::binary>> = hd(light.frames).rgb
    assert <<0x23, 0x21, 0x36, _rest::binary>> = hd(dark.frames).rgb
  end

  test "mix expresso.gifs refuses a name that is not an example", %{tmp_dir: tmp_dir} do
    assert_raise Mix.Error, ~r/unknown example: no-such-example/, fn ->
      Mix.Tasks.Expresso.Gifs.run([tmp_dir, "no-such-example"])
    end
  end

  describe "partition/3" do
    test "the parts together hold each example once, and the parts do not overlap" do
      examples = Mix.Tasks.Expresso.Gifs.examples()

      parts = for index <- 1..2, do: Mix.Tasks.Expresso.Gifs.partition(examples, index, 2)

      names = parts |> List.flatten() |> Enum.map(& &1.name)
      assert Enum.sort(names) == Enum.sort(Enum.map(examples, & &1.name))
      assert names == Enum.uniq(names)
      assert Enum.all?(parts, &(&1 != []))
      assert abs(length(Enum.at(parts, 0)) - length(Enum.at(parts, 1))) <= 1
    end
  end

  test "mix expresso.gifs --partition records one part of the named examples", %{tmp_dir: tmp_dir} do
    [first, second | _] = Mix.Tasks.Expresso.Gifs.examples()
    names = [first.name, second.name]

    capture_io(fn ->
      Mix.Tasks.Expresso.Gifs.run(["--partition", "2/2", tmp_dir | names])
    end)

    files = tmp_dir |> File.ls!() |> Enum.sort()
    assert files == Enum.sort(Mix.Tasks.Expresso.Gifs.files(second))
  end

  test "mix expresso.gifs refuses a partition that is not valid", %{tmp_dir: tmp_dir} do
    for partition <- ["3/2", "0/2", "1/0", "x", "1/2/3"] do
      assert_raise Mix.Error, ~r/invalid partition/, fn ->
        Mix.Tasks.Expresso.Gifs.run(["--partition", partition, tmp_dir])
      end
    end
  end
end
