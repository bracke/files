with Ada.Streams;

with Files.Application.Background_Slots;
with Files.Diagnostics;
with Interfaces;
with Videolib.Readers;
with Videolib.Rendering;
with Videolib.Thumbnails;

package body Files.Application.Film_Pictures is
   use Ada.Strings.Unbounded;
   use type Videolib.Status_Code;
   use type Videolib.Tick;

   --  The most bytes guikit draws as one changing picture, and the most
   --  pixels one of its sides has.
   Most_Bytes : constant := 32 * 1_024 * 1_024;
   Most_Side  : constant := 8_192;

   --  A larger film is fitted into this box, whose every shape is within both.
   Large_Width  : constant := 3_840;
   Large_Height : constant := 2_160;

   function Fitted return Videolib.Rendering.Render_Options is
     (Videolib.Rendering.Default_Options with delta
        Mode   => Videolib.Rendering.Fit_Within,
        Width  => Large_Width,
        Height => Large_Height);

   function Is_Too_Large (Width, Height : Natural) return Boolean is
     (Width > Most_Side or else Height > Most_Side
      or else (Height > 0 and then Width > Most_Bytes / 4 / Height));

   function Picture_Of (Frame : Videolib.Frames.Frame) return Picture is
      Options : Videolib.Rendering.Render_Options := Videolib.Rendering.Default_Options;
      Width   : Natural;
      Height  : Natural;
      Status  : Videolib.Status_Code;
      Result  : Picture;

      procedure Fill (Data : out Guikit.Shared_Bytes.Byte_Buffer) is
         --  Both are packed bytes, and the destination is the callee's alone
         --  until Fill is done.
         pragma Compile_Time_Error
           (Guikit.Shared_Bytes.Byte_Buffer'Component_Size /= Videolib.Byte_Array'Component_Size,
            "pixels are laid out differently");
         Target : Videolib.Byte_Array (1 .. Ada.Streams.Stream_Element_Offset (Data'Length))
           with Import, Address => Data'Address;
         Report : Videolib.Rendering.Render_Report;
      begin
         Videolib.Rendering.Render_To
           (Frame, Target, Videolib.Byte_Count (Width * 4), Report, Status, Options);
      end Fill;
   begin
      if Videolib.Frames.Is_Null (Frame) then
         return Result;
      end if;
      Videolib.Rendering.Output_Size (Videolib.Frames.Info (Frame), Options, Width, Height, Status);
      if Status = Videolib.Ok and then Is_Too_Large (Width, Height)
      then
         Options := Fitted;
         Videolib.Rendering.Output_Size (Videolib.Frames.Info (Frame), Options, Width, Height, Status);
      end if;
      if Status /= Videolib.Ok or else Width = 0 or else Height = 0 then
         return Result;
      end if;
      Result := (Guikit.Shared_Bytes.Create (Width * Height * 4, Fill'Access), Width, Height);
      return (if Status = Videolib.Ok then Result else (others => <>));
   end Picture_Of;

   --  An image as a picture; none of one that is not whole.
   function Packed (Image : Imagelib.Image) return Picture is
      procedure Fill (Data : out Guikit.Shared_Bytes.Byte_Buffer) is
         Next : Natural := Data'First;
      begin
         for Value of Image.Pixels loop
            Data (Next) := Interfaces.Unsigned_8 (Value);
            Next := Next + 1;
         end loop;
      end Fill;
   begin
      return
        (if Image.Width = 0 or else Image.Height = 0
           or else Natural (Image.Pixels.Length) /= Image.Width * Image.Height * 4
         then (others => <>)
         else (Guikit.Shared_Bytes.Create (Image.Width * Image.Height * 4, Fill'Access), Image.Width, Image.Height));
   end Packed;

   function Picture_Of
     (Frame : Videolib.Frames.Frame;
      Draw  : not null access procedure (Image : in out Imagelib.Image)) return Picture
   is
      Options : Videolib.Rendering.Render_Options := Videolib.Rendering.Default_Options;
      Width   : Natural;
      Height  : Natural;
      Status  : Videolib.Status_Code;
      Image   : Imagelib.Image;
      Report  : Videolib.Rendering.Render_Report;
   begin
      if Videolib.Frames.Is_Null (Frame) then
         return (others => <>);
      end if;
      Videolib.Rendering.Output_Size (Videolib.Frames.Info (Frame), Options, Width, Height, Status);
      if Status = Videolib.Ok and then Is_Too_Large (Width, Height) then
         Options := Fitted;
      end if;
      Videolib.Rendering.Render (Frame, Image, Report, Status, Options);
      if Status /= Videolib.Ok then
         return (others => <>);
      end if;
      Draw (Image);
      return Packed (Image);
   end Picture_Of;

   --  Which picture of a film is read.
   --  @field Stamp The file's revision.
   --  @field Place Milliseconds from its beginning.
   --  @field Draft The nearest that is quick to read will do.
   --  @field First Nothing was asked of the film yet.
   type Wish is record
      Stamp : Unbounded_String;
      Place : Natural := 0;
      Draft : Boolean := False;
      First : Boolean := False;
   end record;

   function Read (Path : String; Arguments : Wish) return Picture is
      Request : Videolib.Thumbnails.Thumbnail_Request :=
        (Policy      =>
           (if Arguments.First then Videolib.Thumbnails.At_Fraction else Videolib.Thumbnails.At_Time),
         Time        => Videolib.Tick (Arguments.Place) * 1_000_000,
         Numerator   => 1,
         Denominator => 10,
         Mode        =>
           (if Arguments.First or else Arguments.Draft then Videolib.Readers.Previous_Sync
            else Videolib.Readers.Exact_At_Or_After),
         Render      => Fitted,
         others      => <>);
      Image   : Imagelib.Image;
      Report  : Videolib.Thumbnails.Thumbnail_Report;
      Status  : Videolib.Status_Code;
   begin
      Videolib.Thumbnails.Extract_File (Path, Request, Image, Report, Status);
      if Status /= Videolib.Ok then
         --  Past its last picture, or a film that says no length.
         Request.Policy :=
           (if Arguments.First then Videolib.Thumbnails.First_Frame else Videolib.Thumbnails.At_Time);
         Request.Mode := Videolib.Readers.Previous_Sync;
         Videolib.Thumbnails.Extract_File (Path, Request, Image, Report, Status);
      end if;
      return (if Status = Videolib.Ok then Packed (Image) else (others => <>));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Application.Film_Pictures");
         return (others => <>);
   end Read;

   function Nothing return Picture is ((others => <>));

   --  The view notes that it was answered, with a picture or without.
   function Always (Value : Picture) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Slots is new Files.Application.Background_Slots
     (Parameters  => Wish,
      Result      => Picture,
      Work        => Read,
      Failed      => Nothing,
      Handed_Once => Always);

   procedure Follow_Still
     (Owner   : Window_Key;
      Path    : String;
      Stamp   : String;
      Order   : Files.Sound_Types.Sound_Order;
      Place   : Natural;
      Holding : Boolean;
      View    : in out Film_View;
      Changed : out Boolean)
   is
      First : constant Boolean := Order.Serial = 0 and then not Holding;
      Found : Picture;
      Ready : Boolean;
      Asked : Boolean;
   begin
      Changed := False;
      if not View.Is_Asked then
         if View.Is_Read
           and then (if Holding then View.Place = Place
                     else View.Seeks = Order.Seeks and then not View.Is_Draft)
         then
            return;
         end if;
         View.Is_Asked := True;
         View.Asked_Place := Place;
         View.Asked_Draft := Holding;
      end if;
      declare
         Wanted : constant Wish :=
           (Stamp => To_Unbounded_String (Stamp),
            Place => View.Asked_Place,
            Draft => View.Asked_Draft,
            First => First and then not View.Asked_Draft);
      begin
         Slots.Take (Owner, Path, Wanted, Found, Ready, Asked);
         if not Asked then
            Slots.Request (Owner, Path, Wanted);
         elsif Ready then
            View.Is_Asked := False;
            View.Is_Read := True;
            View.Place := View.Asked_Place;
            View.Seeks := Order.Seeks;
            --  One read for a place that was left meanwhile is a draft too.
            View.Is_Draft := View.Asked_Draft or else View.Asked_Place /= Place;
            if Found.Width > 0 then
               View.Shown := Found;
               Changed := True;
            end if;
         end if;
      end;
   end Follow_Still;

   procedure Release (Owner : Window_Key) is
   begin
      Slots.Release (Owner);
   end Release;

end Files.Application.Film_Pictures;
