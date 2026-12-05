with Files.Hex_Text;
with Files.IO.Record_Fields;

package body Files.File_System.Digests is

   function Hex (Digest : CryptoLib.Hashes.SHA256_Digest) return Hex_Digest is
      Result : Hex_Digest;
   begin
      for Index in Digest'Range loop
         Result ((Index - Digest'First) * 2 + 1 .. (Index - Digest'First) * 2 + 2) :=
           Files.Hex_Text.Byte_Lower (Natural (Digest (Index)));
      end loop;
      return Result;
   end Hex;

   procedure Update (Context : in out CryptoLib.Hashes.SHA256_Context; Text : String) is
   begin
      if Text'Length > 0 then
         CryptoLib.Hashes.Update (Context, Files.IO.Record_Fields.To_Bytes (Text));
      end if;
   end Update;

   function SHA256_Hex (Text : String) return Hex_Digest is
      Context : CryptoLib.Hashes.SHA256_Context;
   begin
      CryptoLib.Hashes.Initialize_SHA256 (Context);
      Update (Context, Text);
      return Hex (CryptoLib.Hashes.Finalize (Context));
   end SHA256_Hex;
end Files.File_System.Digests;
