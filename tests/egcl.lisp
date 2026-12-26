;;;; Slot inspection and callable instances required by cl-iparse.
;;;; Run after (asdf:load-system :closer-mop); also portable to SBCL.

(defclass mop-parent () ((a :initarg :a)))
(defclass mop-child (mop-parent) ((b :initarg :b)))
(make-instance 'mop-child)
(assert (equal (sort (mapcar #'c2mop:slot-definition-name (c2mop:class-slots (find-class 'mop-child))) #'string< :key #'symbol-name) '(a b)))
(defclass mop-callable () ((value :initarg :value)) (:metaclass c2mop:funcallable-standard-class))
(let ((instance (make-instance 'mop-callable :value 7)))
  (c2mop:set-funcallable-instance-function instance (lambda (x) (+ x (slot-value instance 'value))))
  (assert (= 12 (funcall instance 5))))
(format t "CLOSER-MOP-OK~%")

;;;; Generic function and method introspection (EGCL GitHub #508).
(defclass mop-kernel () ())
(defgeneric mop-probe (x &key tol))
(defmethod mop-probe ((x mop-kernel) &key tol) tol)
(let ((gfs (c2mop:specializer-direct-generic-functions (find-class 'mop-kernel))))
  (assert (member #'mop-probe gfs))
  (let ((method (first (c2mop:specializer-direct-methods (find-class 'mop-kernel)))))
    (assert (eq (c2mop:method-generic-function method) #'mop-probe))
    (assert (equal (c2mop:method-specializers method) (list (find-class 'mop-kernel))))))
(assert (equal (c2mop:generic-function-lambda-list #'mop-probe) '(x &key tol)))
(assert (eq (c2mop:generic-function-name #'mop-probe) 'mop-probe))
(assert (= 1 (length (c2mop:generic-function-methods #'mop-probe))))
(assert (equal (c2mop:class-direct-superclasses (find-class 'mop-kernel))
               (list (find-class 'standard-object))))
(multiple-value-bind (methods definitive)
    (c2mop:compute-applicable-methods-using-classes #'mop-probe (list (find-class 'mop-kernel)))
  (assert definitive)
  (assert (equal methods (c2mop:generic-function-methods #'mop-probe))))
(format t "CLOSER-MOP-GF-OK~%")

;;;; The rest of the protocol EGCL-MOP provides is c2mop's (evergreen
;;;; eg2-zwp6): metaobject classes, readers, and the generic functions a
;;;; metaclass specializes, which EGCL itself calls.
(assert (equal '(:initargs (:x) :name x)
               (c2mop:fix-slot-initargs '(:initargs (:x) :name x))))
(assert (listp (c2mop:class-slots (find-class 'standard-class))))
(assert (c2mop:classp (find-class 'mop-child)))
(assert (not (c2mop:classp 'mop-child)))
(assert (c2mop:subclassp 'mop-child 'mop-parent))
(c2mop:ensure-finalized (find-class 'mop-child))
(assert (c2mop:class-finalized-p (find-class 'mop-child)))
(assert (typep (c2mop:class-prototype (find-class 'mop-child)) 'mop-child))
(assert (every (lambda (s) (typep s 'c2mop:effective-slot-definition))
               (c2mop:class-slots (find-class 'mop-child))))
(assert (every (lambda (s) (typep s 'c2mop:standard-direct-slot-definition))
               (c2mop:class-direct-slots (find-class 'mop-child))))
(assert (functionp (c2mop:slot-definition-initfunction
                    (first (c2mop:class-direct-slots
                            (defclass mop-initform () ((z :initform (+ 1 2)))))))))

;; A metaclass whose instances count slot reads, through c2mop's own
;; SLOT-VALUE-USING-CLASS and VALIDATE-SUPERCLASS.
(defclass counting-class (standard-class) ((reads :initform 0 :accessor reads)))
(defmethod c2mop:validate-superclass ((class counting-class) (super standard-class)) t)
(defmethod c2mop:slot-value-using-class :before ((class counting-class) object slot)
  (declare (ignore object slot))
  (incf (reads class)))
(defclass counted () ((v :initarg :v)) (:metaclass counting-class))
(let ((object (make-instance 'counted :v 3)))
  (assert (= 3 (slot-value object 'v)))
  (assert (= 3 (slot-value object 'v)))
  (assert (= 2 (reads (find-class 'counted)))))

;; COMPUTE-SLOTS and EFFECTIVE-SLOT-DEFINITION-CLASS are c2mop's too.
(defclass extra-slot-class (standard-class) ())
(defmethod c2mop:validate-superclass ((class extra-slot-class) (super standard-class)) t)
(defmethod c2mop:compute-slots ((class extra-slot-class))
  (remove 'hidden (call-next-method) :key #'c2mop:slot-definition-name))
(defclass trimmed () ((shown :initform 1) (hidden :initform 2)) (:metaclass extra-slot-class))
(assert (equal '(shown) (mapcar #'c2mop:slot-definition-name
                                (c2mop:class-slots (c2mop:ensure-finalized (find-class 'trimmed))))))
(format t "CLOSER-MOP-PROTOCOL-OK~%")
