with Files.Types;

--  Several PDFs made one.
package Files.Documents.Joining is

   --  What became of it.
   --  @enum Joined The new document is there.
   --  @enum Unreadable The document named cannot be read, or asks for a password.
   --  @enum Failed The new document could not be written.
   --  @enum Stopped It was given up.
   type Outcome is (Joined, Unreadable, Failed, Stopped);

   --  Write a new document of all the pages of Paths, in that order, with
   --  their outlines and forms. The documents stay as they are.
   --
   --  @param Paths The documents, two at least.
   --  @param Target The file to make.
   --  @param Work An empty folder for what is made on the way.
   --  @param Stop Asked between two documents whether to give up.
   --  @param Result What became of it.
   --  @param Problem The document that is Unreadable, else "".
   procedure Join
     (Paths   : Files.Types.String_Vectors.Vector;
      Target  : String;
      Work    : String;
      Stop    : not null access function return Boolean;
      Result  : out Outcome;
      Problem : out Files.Types.UString)
     with Pre => Natural (Paths.Length) >= 2;

end Files.Documents.Joining;
