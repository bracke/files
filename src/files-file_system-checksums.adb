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

   --  Path's bytes, piece by piece.
   --  @return Whether it was read to its end.
   function Read_Through
     (Path : String; Take : not null access procedure (Bytes : Ada.Streams.Stream_Element_Array)) return Boolean
   is
      use Ada.Streams;
      use type GNAT.OS_Lib.File_Descriptor;
      Supported  : Boolean;
      Descriptor : constant GNAT.OS_Lib.File_Descriptor := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      Buffer     : Stream_Element_Array (1 .. Files.Types.IO_Chunk_Bytes);
      Count      : Integer;
   begin
      pragma Unreferenced (Supported);
      if Descriptor = GNAT.OS_Lib.Invalid_FD then
         return False;
      end if;
      loop
         Count := GNAT.OS_Lib.Read (Descriptor, Buffer'Address, Buffer'Length);
         exit when Count <= 0;
         Take (Buffer (1 .. Stream_Element_Offset (Count)));
      end loop;
      GNAT.OS_Lib.Close (Descriptor);
      return Count = 0;
   end Read_Through;

   --  One kind of checksum over a whole file.
   generic
      type Context is private;
      type Digest is private;
      with procedure Start (Item : out Context);
      with procedure Update (Item : in out Context; Bytes : Ada.Streams.Stream_Element_Array);
      with function Finish (Item : in out Context) return Digest;
      with function Hex (Value : Digest) return String;
   function Checksum_By (Path : String) return Checksum;

   function Checksum_By (Path : String) return Checksum is
      State : Context;

      procedure Take (Bytes : Ada.Streams.Stream_Element_Array) is
      begin
         Update (State, Bytes);
      end Take;
   begin
      Start (State);
      return
        (if Read_Through (Path, Take'Access)
         then (Read => True, Hex => Ada.Strings.Unbounded.To_Unbounded_String (Hex (Finish (State))))
         else (others => <>));
   end Checksum_By;

   function Hex_Of (Value : Ada.Streams.Stream_Element_Array) return String is
      use type Ada.Streams.Stream_Element;
      use type Ada.Streams.Stream_Element_Offset;
      Letters : constant String := "0123456789abcdef";
   begin
      return Result : String (1 .. 2 * Value'Length) do
         for Index in Value'Range loop
            declare
               Place : constant Positive := 2 * Natural (Index - Value'First) + 1;
            begin
               Result (Place) := Letters (Natural (Value (Index) / 16) + 1);
               Result (Place + 1) := Letters (Natural (Value (Index) mod 16) + 1);
            end;
         end loop;
      end return;
   end Hex_Of;

   package Hashes renames CryptoLib.Hashes;
   use type Ada.Streams.Stream_Element_Offset;

   function Hex (Value : Hashes.MD5_Digest) return String is
     (Hex_Of ([for Index in 1 .. Ada.Streams.Stream_Element_Offset (Value'Length) => Value (Positive (Index))]));
   function Hex (Value : Hashes.SHA1_Digest) return String is
     (Hex_Of ([for Index in 1 .. Ada.Streams.Stream_Element_Offset (Value'Length) => Value (Positive (Index))]));
   function Hex (Value : Hashes.SHA384_Digest) return String is
     (Hex_Of ([for Index in 1 .. Ada.Streams.Stream_Element_Offset (Value'Length) => Value (Positive (Index))]));
   function Hex (Value : Hashes.SHA512_Digest) return String is
     (Hex_Of ([for Index in 1 .. Ada.Streams.Stream_Element_Offset (Value'Length) => Value (Positive (Index))]));

   function MD5_Of is new Checksum_By
     (Hashes.MD5_Context, Hashes.MD5_Digest, Hashes.Initialize_MD5, Hashes.Update, Hashes.Finalize, Hex);
   function SHA1_Of is new Checksum_By
     (Hashes.SHA1_Context, Hashes.SHA1_Digest, Hashes.Initialize_SHA1, Hashes.Update, Hashes.Finalize, Hex);
   function SHA384_Of is new Checksum_By
     (Hashes.SHA384_Context, Hashes.SHA384_Digest, Hashes.Initialize_SHA384, Hashes.Update, Hashes.Finalize, Hex);
   function SHA512_Of is new Checksum_By
     (Hashes.SHA512_Context, Hashes.SHA512_Digest, Hashes.Initialize_SHA512, Hashes.Update, Hashes.Finalize, Hex);

   function Checksum_Of (Path : String; Hex_Length : Positive) return Checksum is
     (case Hex_Length is
         when 32     => MD5_Of (Path),
         when 40     => SHA1_Of (Path),
         when 96     => SHA384_Of (Path),
         when 128    => SHA512_Of (Path),
         when others => SHA256_Of (Path));

end Files.File_System.Checksums;
