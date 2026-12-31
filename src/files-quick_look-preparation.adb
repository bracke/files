with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Files.File_System;
with Files.File_System.Embedded_Pictures;
with Files.File_System.Text_Pieces;
with Files.File_System.Thumbnails;

package body Files.Quick_Look.Preparation is
   use Ada.Strings.Unbounded;

   --  Lines shown before the one a search found.
   Lines_Before : constant := 200;

   --  The most bytes shown before it, so that it is shown itself.
   Bytes_Before : constant := Max_Preview_Bytes / 2;

   --  Show the text around a line further down than a preview reads.
   procedure Show_Part (Content : in out Quick_Look_Content; Path : String; Line : Positive) is
      First   : constant Positive := Positive'Max (1, Line - Lines_Before);
      Text    : Unbounded_String;
      --  The number of Text's first line.
      From    : Positive := First;
      --  The number of the line the next byte is on.
      Next    : Positive := 1;
      Is_Text : Boolean;
      Whole   : Boolean;

      --  Drop whole lines at Text's start until Bytes_Before are left at
      --  most; of a line longer than that, not yet at its end, nothing is
      --  kept and the rest of it is not taken (From is past it).
      procedure Trim is
         Stop : Natural := 0;
      begin
         if Length (Text) <= Bytes_Before then
            return;
         end if;
         while Length (Text) - Stop > Bytes_Before loop
            Stop := Index (Text, [1 => ASCII.LF], Stop + 1);
            if Stop = 0 then
               Text := Null_Unbounded_String;
               From := Next + 1;
               return;
            end if;
            From := From + 1;
         end loop;
         Delete (Text, 1, Stop);
      end Trim;

      function Take (Piece : String) return Boolean is
         Start : Positive := Piece'First;
      begin
         while Next < Line and then Start <= Piece'Last loop
            declare
               Stop : constant Natural :=
                 Ada.Strings.Fixed.Index (Piece (Start .. Piece'Last), [1 => ASCII.LF]);
               Last : constant Natural := (if Stop = 0 then Piece'Last else Stop);
            begin
               if Next >= From then
                  Append (Text, Piece (Start .. Last));
                  Trim;
               end if;
               if Stop > 0 then
                  Next := Next + 1;
               end if;
               Start := Last + 1;
            end;
         end loop;
         if Next >= Line then
            Append
              (Text, Piece (Start .. Natural'Min (Piece'Last, Start - 1 + Max_Preview_Bytes + 1 - Length (Text))));
         end if;
         return Length (Text) <= Max_Preview_Bytes;
      end Take;
   begin
      Files.File_System.Text_Pieces.Read (Path, Take'Access, Is_Text, Whole);
      if Length (Text) > 0 then
         Content.First_Line := From;
         Split_Lines
           (Slice (Text, 1, Natural'Min (Length (Text), Max_Preview_Bytes)),
            Whole and then Length (Text) <= Max_Preview_Bytes, Content.Text_Lines, Content.Text_Truncated);
         Content.Line_Count :=
           (if Content.Text_Truncated then 0 else From - 1 + Natural (Content.Text_Lines.Length));
      end if;
   end Show_Part;

   function Prepare (Item : Files.Items.Directory_Item) return Quick_Look_Content is
      Name     : constant String := To_String (Item.Name);
      Filetype : constant String := To_String (Item.Filetype);
      Icon_Id  : constant String := To_String (Item.Icon_Id);
      Path     : constant String := To_String (Item.Full_Path);
      Is_Image : constant Boolean :=
        Files.File_System.Thumbnails.Is_Image_Item (Item.Kind, Filetype, Name, Icon_Id);
      --  A PDF's preview is its pages, drawn off the UI thread as an image's
      --  pixels are.
      Document : constant Boolean :=
        not Is_Image and then Files.File_System.Thumbnails.Is_Pdf_Item (Item.Kind, Filetype, Name)
        and then not Files.File_System.Thumbnails.Is_Postscript_Instead (Path);
      --  So is the picture another file holds of itself, a cover.
      Embedded  : constant Boolean :=
        not Document
        and then Files.File_System.Embedded_Pictures.May_Hold_Picture (Item.Kind, Filetype, Name)
        and then not Files.File_System.Embedded_Pictures.Is_Picture_File (Name)
        and then not Files.File_System.Embedded_Pictures.Is_Text_Instead (Path);
      Text_File : constant Boolean :=
        not Is_Image and then not Document and then not Embedded
        and then Item.Kind in Files.Types.File_Content_Kind;
      Read_Ok  : Boolean := False;
      Complete : Boolean := True;
      Raw      : constant String :=
        (if Text_File
         then Files.File_System.Read_Preview_Text (Path, Max_Preview_Bytes, Read_Ok, Complete)
         else "");
      Content : Quick_Look_Content :=
        Prepare_Content
          (Name           => Name,
           Filetype       => Filetype,
           Icon_Id        => Icon_Id,
           Kind           => Item.Kind,
           Size_Available => Item.Size_Available,
           Size           => Item.Size,
           Is_Image       => Is_Image or else Document or else Embedded,
           Image_Path     => Path,
           Raw_Bytes      => Raw,
           Bytes_Complete => Complete or else not Read_Ok);
   begin
      --  The original image, so the preview scales the source rather than the
      --  small thumbnail, is decoded off the UI thread: Poll_Quick_Look asks
      --  for it, and the thumbnail shows until it is in.
      if Content.Kind = Text_Content and then Content.Text_Truncated and then not Item.Found.On_Page
        and then Item.Found.Number > Natural (Content.Text_Lines.Length)
      then
         Show_Part (Content, Path, Item.Found.Number);
      end if;
      Content.Source_Stamp := Source_Stamp_Of (Item);
      Content.Document := Document;
      Content.Embedded := Embedded;
      return Content;
   end Prepare;

end Files.Quick_Look.Preparation;
