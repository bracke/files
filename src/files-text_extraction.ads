with Interfaces;

--  Finding the text in any bytes at all: the whole of them is looked
--  through, whatever they are from, for text in Unicode's encodings at every
--  offset and in the character sets of old systems. No filesystem access but
--  Load's read of the character tables.
package Files.Text_Extraction is

   --  What the sets' bytes mean, and which characters are usual in text.
   type Character_Tables is limited private;

   --  Read the character tables shipped with files.
   --
   --  @param Tables The tables.
   --  @param Path Their file (share/files/text-encodings.data).
   --  @param Loaded False when it could not be read: only Unicode and ASCII
   --    are found then.
   procedure Load (Tables : in out Character_Tables; Path : String; Loaded : out Boolean);

   --  The least characters a piece of text has.
   Least_Characters : constant := 4;

   --  Hand over every piece of text in Data, in order, as UTF-8 with its
   --  line ends as LF. A piece has at least Least_Characters characters,
   --  most of them letters or digits.
   --
   --  @param Tables The character tables.
   --  @param Data The bytes.
   --  @param Put Takes one piece, without a line end after it.
   procedure Find
     (Tables : Character_Tables;
      Data   : String;
      Put    : not null access procedure (Text : String));

private

   type Character_Class is
     (Nothing, White, Digit, Upper, Lower, Letter, Mark, Point, Sign, Ideograph, Rare_Ideograph)
     with Size => 8;

   subtype Unit is Interfaces.Unsigned_16;

   type Class_Table is array (Unit) of Character_Class;
   type Weight_Table is array (Unit) of Interfaces.Integer_8;

   Single_Sets : constant := 25;
   Double_Sets : constant := 5;

   type Single_Table is array (1 .. Single_Sets, Character range Character'Val (128) .. Character'Val (255)) of Unit;
   type Ebcdic_Table is array (Character) of Unit;
   type Double_Table is
     array (1 .. Double_Sets, Character range Character'Val (16#81#) .. Character'Val (16#FE#),
            Character range Character'Val (16#40#) .. Character'Val (16#FE#)) of Unit;

   type Table_Data is record
      Class  : Class_Table := [others => Nothing];
      Weight : Weight_Table := [others => 0];
      Single : Single_Table := [others => [others => 0]];
      Ebcdic : Ebcdic_Table := [others => 0];
      Double : Double_Table := [others => [others => [others => 0]]];
      Known  : Boolean := False;
   end record;

   type Table_Access is access Table_Data;

   type Character_Tables is limited record
      Data : Table_Access;
   end record;

end Files.Text_Extraction;
