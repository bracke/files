with Ada.Strings.Unbounded;
with Files.Sound_Types;
with Guikit.Shared_Bytes;
with Imagelib;
with Videolib.Frames;

--  The pictures of a previewed film as the window draws them, and the one at
--  a place in it, read off the UI thread while the film is not played. What
--  plays it makes its own (Files.Application.Sound_Player). One worker task
--  reads (Files.Application.Background_Slots), a slot for each window.
package Files.Application.Film_Pictures is

   --  A picture: top-down RGBA, as large as the film is shown at its own
   --  size, or smaller where that is more than a window can be given.
   --  Without pixels there is none.
   type Picture is record
      Pixels : Guikit.Shared_Bytes.Bytes;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  A decoded frame as a picture.
   --
   --  @param Frame The frame.
   --  @return The picture; none when it cannot be made.
   function Picture_Of (Frame : Videolib.Frames.Frame) return Picture;

   --  A decoded frame as a picture with something drawn on it.
   --
   --  @param Frame The frame.
   --  @param Draw Draws on it, once it is an image.
   --  @return The picture; none when it cannot be made.
   function Picture_Of
     (Frame : Videolib.Frames.Frame;
      Draw  : not null access procedure (Image : in out Imagelib.Image)) return Picture;

   --  What a window shows of its film, and what it has asked for.
   --  @field Path The film.
   --  @field Stamp Its revision.
   --  @field Shown The picture.
   --  @field Number Which of the player's pictures it is.
   --  @field Place The place it was read for, while the film is not played.
   --  @field Seeks The order's Seeks it is the picture for.
   --  @field Is_Read Place, Seeks and Is_Draft are set.
   --  @field Is_Draft It was read while the position was held, so the one
   --    exactly there is still to come.
   --  @field Is_Asked A picture is being read, for Asked_Place.
   --  @field Asked_Place The place asked for.
   --  @field Asked_Draft Whether it is asked for as a draft.
   type Film_View is record
      Path        : Ada.Strings.Unbounded.Unbounded_String;
      Stamp       : Ada.Strings.Unbounded.Unbounded_String;
      Shown       : Picture;
      Number      : Natural := 0;
      Place       : Natural := 0;
      Seeks       : Natural := 0;
      Is_Read     : Boolean := False;
      Is_Draft    : Boolean := False;
      Is_Asked    : Boolean := False;
      Asked_Place : Natural := 0;
      Asked_Draft : Boolean := False;
   end record;

   --  Bring the view of a film not played, or whose position is held, to
   --  where the order, or the position held, is. One picture is read at a
   --  time, so that some are shown while the position is moved on and on.
   --  Before anything was asked of the film it is the picture a tenth of the
   --  way in, as its thumbnail is: many a film begins black.
   --
   --  @param Owner The window.
   --  @param Path The film.
   --  @param Stamp The file's revision as listed now.
   --  @param Order What was asked of the film.
   --  @param Place The place the sound bar shows.
   --  @param Holding Whether its position is held.
   --  @param View The view, updated.
   --  @param Changed Whether it has another picture now.
   procedure Follow_Still
     (Owner   : Window_Key;
      Path    : String;
      Stamp   : String;
      Order   : Files.Sound_Types.Sound_Order;
      Place   : Natural;
      Holding : Boolean;
      View    : in out Film_View;
      Changed : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Film_Pictures;
