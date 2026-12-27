with Files.File_System_Types;

--  Reading a folder's names within bounds, and the signature that tells
--  whether what it lists has changed. Below Files.File_System, whose listings
--  use both, so that the folder watch's own small program (Files.Watch_Main)
--  can sign a folder without the rest of the filesystem layer.
package Files.IO.Directory_States is

   --  The most entries one directory may list before it counts as hostile.
   Max_Directory_Entries : constant := 1_000_000;

   --  Enumerate names without following links or dropping dangling links.
   --  Raises Use_Error before buffered names exceed the shared entry or byte
   --  budget, so a single hostile directory cannot exhaust process memory.
   --  @param Path Directory to read.
   --  @param Visit Called for each entry other than dot and dot-dot.
   procedure For_Each_Entry
     (Path : String; Visit : not null access procedure (Name : String));

   --  Rolling checksums (directory signatures, thumbnail cache names) all
   --  reduce by this prime, so each fits a Natural.
   Checksum_Modulus : constant := 1_000_000_007;

   --  Fold Value into the rolling checksum Sum: Sum * Step + Value, reduced
   --  by Checksum_Modulus. Step 1 adds Value to a sum of checksums.
   --
   --  @param Sum The checksum so far, below Checksum_Modulus.
   --  @param Value What to fold in, not negative.
   --  @param Step What each fold multiplies Sum by.
   --  @return The new checksum.
   function Mix_Checksum
     (Sum   : Natural;
      Value : Long_Long_Integer;
      Step  : Positive := 131)
      return Natural is
     (Natural
        ((Long_Long_Integer (Sum) * Long_Long_Integer (Step) + Value mod Checksum_Modulus) mod Checksum_Modulus));

   --  Count the entry Name of the directory Result.Path into Result, as
   --  Directory_State does for each entry it reads.
   --
   --  @param Result The signature so far.
   --  @param Name The entry's name.
   procedure Add_To_Signature
     (Result : in out Files.File_System_Types.Directory_Signature;
      Name   : String);

   --  Compute a shallow signature for polling-based directory change detection.
   --
   --  @param Path Directory to inspect.
   --  @return Directory existence, item count, and latest modification time.
   function Directory_State
     (Path : String)
      return Files.File_System_Types.Directory_Signature;

end Files.IO.Directory_States;
