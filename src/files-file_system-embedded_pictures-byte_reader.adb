separate (Files.File_System.Embedded_Pictures)
package body Byte_Reader is
   use type Ada.Streams.Stream_Element_Offset;

   procedure Open (Item : in out Reader; Path : String) is
   begin
      Hostkit.Fs.Open_Stream (Item.File, Ada.Streams.Stream_IO.In_File, Path);
      Item.Size := Long_Long_Integer (Ada.Streams.Stream_IO.Size (Item.File));
   end Open;

   overriding procedure Finalize (Item : in out Reader) is
   begin
      if Ada.Streams.Stream_IO.Is_Open (Item.File) then
         Ada.Streams.Stream_IO.Close (Item.File);
      end if;
   end Finalize;

   function Bytes (Item : in out Reader; Offset : Long_Long_Integer; Count : Natural) return Byte_Array is
      Nothing : constant Byte_Array (1 .. 0) := [];
      Last    : Ada.Streams.Stream_Element_Offset;
   begin
      if Offset < 0 or else Count = 0 or else Offset > Item.Size - Long_Long_Integer (Count) then
         return Nothing;
      end if;
      Ada.Streams.Stream_IO.Set_Index (Item.File, Ada.Streams.Stream_IO.Count (Offset + 1));
      return Data : Byte_Array (1 .. Ada.Streams.Stream_Element_Offset (Count)) do
         Ada.Streams.Stream_IO.Read (Item.File, Data, Last);
         if Last /= Data'Last then
            raise Ada.IO_Exceptions.End_Error;
         end if;
      end return;
   end Bytes;

   function Number
     (Item : in out Reader; Offset : Long_Long_Integer; Width : Positive; Big_Endian : Boolean)
      return Long_Long_Integer
   is
      Data   : constant Byte_Array := Bytes (Item, Offset, Width);
      Result : Long_Long_Integer := 0;
   begin
      if Data'Length = 0 then
         return 0;
      elsif Big_Endian then
         for Value of Data loop
            Result := Result * 256 + Long_Long_Integer (Value);
         end loop;
      else
         for Value of reverse Data loop
            Result := Result * 256 + Long_Long_Integer (Value);
         end loop;
      end if;
      return Result;
   end Number;

   function Text (Data : Byte_Array) return String is
      Result : String (1 .. Data'Length);
   begin
      for Index in Result'Range loop
         Result (Index) := Character'Val (Data (Data'First + Ada.Streams.Stream_Element_Offset (Index) - 1));
      end loop;
      return Result;
   end Text;

end Byte_Reader;
