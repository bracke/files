package body Files.Extension_Labels.Testing is

   procedure Clip
     (Offset : Float;
      Extent : Natural;
      Room   : Natural;
      Skip   : out Natural;
      First  : out Natural;
      Count  : out Natural)
   is
      Span : constant Glyph_Span := Clipped_Span (Offset, Extent, Room);
   begin
      Skip := Span.Source_Skip;
      First := Span.Dest_First;
      Count := Span.Count;
   end Clip;

   function Combined_Coverage (Existing, Added : Interfaces.Unsigned_8) return Interfaces.Unsigned_8
     renames Files.Extension_Labels.Combined_Coverage;

   function Max_Height return Natural is (Files.Extension_Labels.Max_Label_Height);

   function Failures return Natural renames Files.Extension_Labels.Failures;

end Files.Extension_Labels.Testing;
