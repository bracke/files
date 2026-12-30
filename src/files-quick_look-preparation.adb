with Ada.Strings.Unbounded;
with Files.File_System;
with Files.File_System.Text_Pieces;
with Files.File_System.Thumbnails;

package body Files.Quick_Look.Preparation is
   use Ada.Strings.Unbounded;

   --  Lines shown before the one a search found.
   Lines_Before : constant := 200;

   --  Show the text around a line further down than a preview reads.
   procedure Show_Part (Content : in out Quick_Look_Content; Path : String; Line : Positive) is
      First   : constant Positive := Positive'Max (1, Line - Lines_Before);
      Text    : Unbounded_String;
      --  The number of the next piece's first line.
      Next    : Positive := 1;
      Is_Text : Boolean;
      Whole   : Boolean;

      function Take (Piece : String) return Boolean is
         From : Positive := Piece'First;
      begin
         while Next < First and then From <= Piece'Last loop
            if Piece (From) = ASCII.LF then
               Next := Next + 1;
            end if;
            From := From + 1;
         end loop;
         if Next >= First then
            Append
              (Text, Piece (From .. Natural'Min (Piece'Last, From - 1 + Max_Preview_Bytes + 1 - Length (Text))));
         end if;
         return Length (Text) <= Max_Preview_Bytes;
      end Take;
   begin
      Files.File_System.Text_Pieces.Read (Path, Take'Access, Is_Text, Whole);
      if Length (Text) > 0 then
         Content.First_Line := First;
         Split_Lines
           (Slice (Text, 1, Natural'Min (Length (Text), Max_Preview_Bytes)),
            Whole and then Length (Text) <= Max_Preview_Bytes, Content.Text_Lines, Content.Text_Truncated);
         Content.Line_Count :=
           (if Content.Text_Truncated then 0 else First - 1 + Natural (Content.Text_Lines.Length));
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
        not Is_Image and then Files.File_System.Thumbnails.Is_Pdf_Item (Item.Kind, Filetype, Name);
      Text_File : constant Boolean :=
        not Is_Image and then not Document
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
           Is_Image       => Is_Image or else Document,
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
      return Content;
   end Prepare;

end Files.Quick_Look.Preparation;
