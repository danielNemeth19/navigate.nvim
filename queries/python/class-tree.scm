(class_definition
  name: (identifier) @class.name
  body: (block
    [
     (function_definition
        name: (identifier) @method.name) @method
          (decorated_definition
            definition: (function_definition
              name: (identifier) @method.name) @method)
    ])) @class
