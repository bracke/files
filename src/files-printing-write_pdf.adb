with Ada.Containers.Vectors;
with Zlib;

separate (Files.Printing)
--  The pages are deflated straight into the file, so one page is held at a
--  time however many there are. Each is four objects: the page, what draws
--  its picture, the picture, and the picture's length, known once written.
procedure Write_PDF (Job : Print_Job; Shape : Page_Shape; To : String; Outcome : out Print_Outcome) is
   package Offset_Vectors is new Ada.Containers.Vectors (Positive, Stream_Element_Offset);

   Per_Page : constant := 4;
   File     : Stream_IO.File_Type;
   Written  : Stream_Element_Offset := 0;
   --  Where each object from the third on begins; the first two, the
   --  catalogue and the list of pages, are written last.
   Offsets  : Offset_Vectors.Vector;
   Pages    : Natural := 0;

   procedure Put (Data : Stream_Element_Array) is
   begin
      Stream_IO.Write (File, Data);
      Written := Written + Data'Length;
   end Put;

   procedure Put (Text : String) is
   begin
      Put (Stream_Element_Array'[for C of Text => Character'Pos (C)]);
   end Put;

   procedure Begin_Object (Number : Positive) is
   begin
      if Number > 2 then
         Offsets.Append (Written);
      end if;
      Put (Digits_Of (Number) & " 0 obj" & ASCII.LF);
   end Begin_Object;

   --  Pixels as points, to a hundredth.
   function Points (Pixels : Positive) return String is
      Hundredths : constant Natural := Pixels * 7_200 / Shape.Dots;
   begin
      return Digits_Of (Hundredths / 100) & "." & Digits_Of (Hundredths mod 100 / 10) & Digits_Of (Hundredths mod 10);
   end Points;

   procedure Deflate (Data : Stream_Element_Array) is
      Filter  : Zlib.Compression_Filter_Type;
      Buffer  : Stream_Element_Array (1 .. 65_536);
      Next    : Stream_Element_Offset := Data'First;
      In_Last : Stream_Element_Offset;
      Last    : Stream_Element_Offset;
   begin
      Zlib.Deflate_Init (Filter, Header => Zlib.Zlib_Header, Level => 2);
      while Next <= Data'Last loop
         Zlib.Compress
           (Filter, Data (Next .. Stream_Element_Offset'Min (Data'Last, Next + 65_535)), In_Last, Buffer, Last);
         Put (Buffer (1 .. Last));
         Next := In_Last + 1;
      end loop;
      while not Zlib.Compress_Stream_End (Filter) loop
         Zlib.Compress_Flush (Filter, Buffer, Last, Zlib.Finish);
         Put (Buffer (1 .. Last));
      end loop;
      Zlib.Compress_Close (Filter);
   exception
      when others =>
         Zlib.Compress_Close (Filter, Ignore_Error => True);
         raise;
   end Deflate;

   function Put_Page (Pixels : Stream_Element_Array) return Boolean is
      First : constant Positive := 3 + Pages * Per_Page;
      Shown : constant String :=
        "q " & Points (Shape.Width) & " 0 0 " & Points (Shape.Height) & " 0 0 cm /P Do Q";
      Start : Stream_Element_Offset;
   begin
      Pages := Pages + 1;
      Begin_Object (First);
      Put ("<</Type/Page/Parent 2 0 R/MediaBox[0 0 " & Points (Shape.Width) & " " & Points (Shape.Height)
           & "]/Resources<</XObject<</P " & Digits_Of (First + 2) & " 0 R>>>>/Contents "
           & Digits_Of (First + 1) & " 0 R>>" & ASCII.LF & "endobj" & ASCII.LF);
      Begin_Object (First + 1);
      Put ("<</Length " & Digits_Of (Shown'Length) & ">>stream" & ASCII.LF & Shown & ASCII.LF
           & "endstream" & ASCII.LF & "endobj" & ASCII.LF);
      Begin_Object (First + 2);
      Put ("<</Type/XObject/Subtype/Image/Width " & Digits_Of (Shape.Width) & "/Height " & Digits_Of (Shape.Height)
           & "/ColorSpace/DeviceRGB/BitsPerComponent 8/Filter/FlateDecode/Length "
           & Digits_Of (First + 3) & " 0 R>>stream" & ASCII.LF);
      Start := Written;
      Deflate (Pixels);
      declare
         Taken : constant Stream_Element_Offset := Written - Start;
      begin
         Put (ASCII.LF & "endstream" & ASCII.LF & "endobj" & ASCII.LF);
         Begin_Object (First + 3);
         Put (Digits_Of (Natural (Taken)) & ASCII.LF & "endobj" & ASCII.LF);
      end;
      return True;
   end Put_Page;

   --  A line of the table of objects: always twenty bytes.
   function Table_Line (Offset : Stream_Element_Offset) return String is
      Image : constant String := Ada.Strings.Fixed.Trim (Offset'Image, Ada.Strings.Left);
   begin
      return [1 .. 10 - Image'Length => '0'] & Image & " 00000 n " & ASCII.LF;
   end Table_Line;

   procedure Finish_File is
      Catalogue, List, Table : Stream_Element_Offset;
   begin
      Catalogue := Written;
      Begin_Object (1);
      Put ("<</Type/Catalog/Pages 2 0 R>>" & ASCII.LF & "endobj" & ASCII.LF);
      List := Written;
      Begin_Object (2);
      Put ("<</Type/Pages/Count " & Digits_Of (Pages) & "/Kids[");
      for Page in 0 .. Pages - 1 loop
         Put (Digits_Of (3 + Page * Per_Page) & " 0 R ");
      end loop;
      Put ("]>>" & ASCII.LF & "endobj" & ASCII.LF);
      Table := Written;
      Put ("xref" & ASCII.LF & "0 " & Digits_Of (Natural (Offsets.Length) + 3) & ASCII.LF
           & "0000000000 65535 f " & ASCII.LF & Table_Line (Catalogue) & Table_Line (List));
      for Offset of Offsets loop
         Put (Table_Line (Offset));
      end loop;
      Put ("trailer" & ASCII.LF & "<</Size " & Digits_Of (Natural (Offsets.Length) + 3) & "/Root 1 0 R>>" & ASCII.LF
           & "startxref" & ASCII.LF & Ada.Strings.Fixed.Trim (Table'Image, Ada.Strings.Left) & ASCII.LF
           & "%%EOF" & ASCII.LF);
   end Finish_File;
begin
   Hostkit.Fs.Create_Stream (File, Stream_IO.Out_File, To);
   Put ("%PDF-1.4" & ASCII.LF);
   Draw_Pages (Job, Shape, Put_Page'Access, Outcome);
   if Outcome = Print_Accepted then
      Finish_File;
   end if;
   Stream_IO.Close (File);
exception
   when others =>
      if Stream_IO.Is_Open (File) then
         Stream_IO.Close (File);
      end if;
      raise;
end Write_PDF;
