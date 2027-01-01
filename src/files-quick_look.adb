with Files.Text_Encoding;
with Ada.Calendar.Formatting;
with Ada.Strings.Unbounded;
with Interfaces;

package body Files.Quick_Look is
   use Ada.Strings.Unbounded;

   procedure Split_Lines
     (Raw_Bytes : String;
      Complete  : Boolean;
      Lines     : out Guikit.Text_Lines.List;
      Truncated : out Boolean)
   is
      From : Positive := Raw_Bytes'First;

      procedure Add (Last : Natural) is
         --  Without a CR before the line end.
         Stop : constant Natural :=
           (if Last >= From and then Raw_Bytes (Last) = ASCII.CR then Last - 1 else Last);
      begin
         Lines.Append (To_Unbounded_String (Raw_Bytes (From .. Stop)));
      end Add;
   begin
      Lines.Clear;
      Truncated := not Complete;

      for Index in Raw_Bytes'Range loop
         if Raw_Bytes (Index) = ASCII.LF then
            if Lines.Length >= Max_Preview_Lines then
               Truncated := True;
               return;
            end if;
            Add (Index - 1);
            From := Index + 1;
         end if;
      end loop;

      --  Any trailing partial line (a text that does not end in LF).
      if From <= Raw_Bytes'Last then
         if Lines.Length >= Max_Preview_Lines then
            Truncated := True;
         elsif Complete then
            Add (Raw_Bytes'Last);
         elsif Lines.Is_Empty then
            Add (From + Files.Text_Encoding.Trim_To_Character (Raw_Bytes (From .. Raw_Bytes'Last))'Length - 1);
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
               Content.Line_Count := Content.Text_Lines.Length;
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
