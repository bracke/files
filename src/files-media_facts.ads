with Ada.Calendar;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Files.Types;

--  What the Details list's media columns show of a file: a picture's or
--  film's size in pixels, how long a sound or film is, and who plays it. Read
--  from the files themselves off the window's thread
--  (Files.Application.Media_Reader) and kept by the model
--  (Files.Model.Media_Details).
package Files.Media_Facts is

   --  Width and Height are 0, Milliseconds is 0, Artist is empty and Taken is
   --  Files.Types.Unknown_Time where the
   --  file does not say.
   type Facts is record
      Width        : Natural := 0;
      Height       : Natural := 0;
      Milliseconds : Natural := 0;
      Artist       : Ada.Strings.Unbounded.Unbounded_String;
      Taken        : Ada.Calendar.Time := Files.Types.Unknown_Time;
   end record;

   --  @param Item What is known of a file.
   --  @return Whether it says when it was taken.
   function Has_Date (Item : Facts) return Boolean;

   --  Whether files of this type have any such facts: pictures, sounds and
   --  films.
   --
   --  @param Filetype A filetype identifier (MIME type).
   --  @return True for an image/, audio/ or video/ type.
   function Is_Media (Filetype : String) return Boolean;

   --  A listed file to read: its path, its type and its time as listed, by
   --  which facts read before it changed are told apart.
   type Target is record
      Path     : Ada.Strings.Unbounded.Unbounded_String;
      Filetype : Ada.Strings.Unbounded.Unbounded_String;
      Listed   : Ada.Calendar.Time := Files.Types.Unknown_Time;
   end record;

   package Target_Vectors is new Ada.Containers.Vectors (Positive, Target);

   --  One file read.
   type Answer is record
      Path   : Ada.Strings.Unbounded.Unbounded_String;
      Listed : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Found  : Facts;
   end record;

   package Answer_Vectors is new Ada.Containers.Vectors (Positive, Answer);

   --  What a music file says of itself that can be changed.
   type Sound_Field is (Title, Artist, Album, Genre, Year, Comment);

   --  Each field's text, "" where the file has none.
   type Sound_Details is array (Sound_Field) of Ada.Strings.Unbounded.Unbounded_String;

   --  A change of one of them as one text, which a job is handed.
   --
   --  @param Field What is changed.
   --  @param Value What it is to say.
   --  @return The two, for Detail_Field and Detail_Value.
   function Detail_Text (Field : Sound_Field; Value : String) return String is (Field'Image & "=" & Value);

   --  @param Text A change, as Detail_Text gives it.
   --  @return What is changed.
   --  @raise Constraint_Error for any other text.
   function Detail_Field (Text : String) return Sound_Field;

   --  @param Text A change, as Detail_Text gives it.
   --  @return What it is to say.
   function Detail_Value (Text : String) return String;

end Files.Media_Facts;
