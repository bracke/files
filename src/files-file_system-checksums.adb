with Ada.Streams;
with Ada.Strings.Unbounded;
with CryptoLib.Hashes;
with GNAT.OS_Lib;
with Hostkit.Regular_Files;

with Files.Diagnostics;
with Files.File_System.Digests;

package body Files.File_System.Checksums is

   function SHA256_Of
     (Path  : String;
      Up_To : Natural := 0;
      Stop  : access function return Boolean := null) return Checksum
   is
      use Ada.Streams;
      use type GNAT.OS_Lib.File_Descriptor;
      Supported  : Boolean;
      Descriptor : constant GNAT.OS_Lib.File_Descriptor := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      Buffer     : Stream_Element_Array (1 .. Files.Types.IO_Chunk_Bytes);
      Context    : CryptoLib.Hashes.SHA256_Context;
      Count      : Integer := 0;
      Left       : Natural := Up_To;
   begin
      pragma Unreferenced (Supported);
      if Descriptor = GNAT.OS_Lib.Invalid_FD then
         return (others => <>);
      end if;
      CryptoLib.Hashes.Initialize_SHA256 (Context);
      loop
         if Stop /= null and then Stop.all then
            Count := -1;
            exit;
         end if;
         Count := GNAT.OS_Lib.Read
           (Descriptor, Buffer'Address, (if Up_To = 0 then Buffer'Length else Natural'Min (Left, Buffer'Length)));
         exit when Count <= 0;
         CryptoLib.Hashes.Update (Context, Buffer (1 .. Stream_Element_Offset (Count)));
         if Up_To > 0 then
            Left := Left - Count;
            exit when Left = 0;
         end if;
      end loop;
      GNAT.OS_Lib.Close (Descriptor);
      if Count < 0 then
         return (others => <>);
      end if;
      return
        (Read => True,
         Hex  =>
           Ada.Strings.Unbounded.To_Unbounded_String
             (Files.File_System.Digests.Hex (CryptoLib.Hashes.Finalize (Context))));
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.File_System.Checksums.SHA256_Of");
         if Descriptor /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (Descriptor);
         end if;
         return (others => <>);
   end SHA256_Of;

end Files.File_System.Checksums;
