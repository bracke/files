with Files.Text_Encoding;
with Ada.Calendar.Formatting;
with Ada.Strings.Unbounded;
with Interfaces;

package body Files.Quick_Look is
   use Ada.Strings.Unbounded;

   --  Split Raw_Bytes into at most Max_Preview_Lines lines on LF boundaries,
   --  stripping a trailing CR from each line. Truncated is set when the input
   --  holds more lines than the cap, or when Complete is False: the bytes are
   --  then a prefix of the file, so their last line was cut off -- it is
   --  dropped, or, when it is the only line, cut back to a whole character.
   procedure Split_Lines
     (Raw_Bytes : String;
      Complete  : Boolean;
      Lines     : out Files.Types.String_Vectors.Vector;
      Truncated : out Boolean)
   is
      Current : Unbounded_String;
      Started : Boolean := False;

      procedure Flush is
         Raw  : constant String := To_String (Current);
         Last : Natural := Raw'Last;
      begin
         if Raw'Length > 0 and then Raw (Raw'Last) = ASCII.CR then
            Last := Raw'Last - 1;
         end if;
         Lines.Append (To_Unbounded_String (Raw (Raw'First .. Last)));
         Current := Null_Unbounded_String;
      end Flush;
   begin
      Lines.Clear;
      Truncated := not Complete;

      for Char of Raw_Bytes loop
         Started := True;
         if Char = ASCII.LF then
            if Natural (Lines.Length) >= Max_Preview_Lines then
               Truncated := True;
               return;
            end if;
            Flush;
         else
            Append (Current, Char);
         end if;
      end loop;

      --  Emit any trailing partial line (a file that does not end in LF).
      if Started and then Length (Current) > 0 then
         if Natural (Lines.Length) >= Max_Preview_Lines then
            Truncated := True;
         elsif Complete then
            Flush;
         elsif Lines.Is_Empty then
            Current := To_Unbounded_String (Files.Text_Encoding.Trim_To_Character (To_String (Current)));
            Flush;
         end if;
      end if;
   end Split_Lines;

   function Prepare_Content
     (Name           : String;
      Filetype       : String;
      Icon_Id        : String;
      Kind           : Files.Types.Item_Kind;
      Size_Available : Boolean;
      Size           : Long_Long_Integer;
      Is_Image       : Boolean;
      Image_Path     : String;
      Raw_Bytes      : String;
      Bytes_Complete : Boolean := True)
      return Quick_Look_Content
   is
      Content : Quick_Look_Content;
   begin
      Content.Name           := To_Unbounded_String (Name);
      Content.Filetype       := To_Unbounded_String (Filetype);
      Content.Icon_Id        := To_Unbounded_String (Icon_Id);
      Content.Size_Available := Size_Available;
      Content.Size           := Size;
      Content.Image_Path     := To_Unbounded_String (Image_Path);

      if Is_Image then
         Content.Kind := Image_Content;
         return Content;
      end if;

      --  Only ordinary and executable regular files are candidates for text
      --  preview; directories, symlinks, and unknown entries fall back to the
      --  info card, as do empty or binary reads.
      if Kind not in Files.Types.File_Content_Kind or else Raw_Bytes'Length = 0 then
         Content.Kind := Info_Content;
         return Content;
      end if;
      declare
         --  Shown as content search reads it: UTF-16 and Windows-1252 text
         --  decoded.
         Text : constant String := Files.Text_Encoding.Searchable_Text (Raw_Bytes, Complete => Bytes_Complete);
      begin
         if Files.Text_Encoding.Looks_Binary (Text) then
            Content.Kind := Info_Content;
         else
            Content.Kind := Text_Content;
            Split_Lines (Text, Bytes_Complete, Content.Text_Lines, Content.Text_Truncated);
            if not Content.Text_Truncated then
               Content.Line_Count := Natural (Content.Text_Lines.Length);
            end if;
         end if;
      end;

      return Content;
   end Prepare_Content;

   function Source_Stamp_Of (Item : Files.Items.Directory_Item) return UString is
     (To_Unbounded_String
        (Long_Long_Integer'Image (Item.Size)
         & (if Item.Modified_Available
            then " " & Ada.Calendar.Formatting.Image (Item.Modified_Time, Include_Time_Fraction => True)
            else "")));

   --  How much of the paper's red, green and blue a mark leaves.
   type Marker is array (1 .. 3) of Natural;
   Markers : constant array (Mark_Kind) of Marker :=
     [Match_Mark         => [255, 235, 110],
      Current_Match_Mark => [255, 165, 60],
      Selection_Mark     => [150, 195, 255]];

   procedure Mark
     (Pixels        : in out Guikit.Shared_Bytes.Byte_Vectors.Vector;
      Width, Height : Natural;
      Left, Top     : Integer;
      Right, Bottom : Integer;
      Kind          : Mark_Kind)
   is
      Pen : constant Marker := Markers (Kind);
      At_Byte : Positive;
   begin
      for Y in Integer'Max (0, Top) .. Integer'Min (Height, Bottom) - 1 loop
         for X in Integer'Max (0, Left) .. Integer'Min (Width, Right) - 1 loop
            for Channel in Marker'Range loop
               At_Byte := (Y * Width + X) * 4 + Channel;
               Pixels.Replace_Element
                 (At_Byte, Interfaces.Unsigned_8 (Natural (Pixels.Element (At_Byte)) * Pen (Channel) / 255));
            end loop;
         end loop;
      end loop;
   end Mark;

end Files.Quick_Look;
